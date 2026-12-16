--[[
	Draws what the physics sees, on this screen only: lines in the air, never parts. Nothing here can
	be touched, hit by a ray or seen by anyone else, so it cannot change how a car drives.

	Car visuals show the player's own car. The ones that read its wheels need the player to be driving
	it, because only then does this client simulate it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local VehicleAppearance = require(ReplicatedStorage.Shared.Vehicles.VehicleAppearance)
local Telemetry = require("./Telemetry")

export type Visual = { id: string, label: string, group: string }
export type NearPrompt = { prompt: ProximityPrompt, position: Vector3, distance: number }
type Pen = {
	line: (from: Vector3, to: Vector3, color: Color3) -> (),
	arrow: (from: Vector3, along: Vector3, color: Color3) -> (),
	box: (frame: CFrame, size: Vector3, color: Color3) -> (),
	text: (at: Vector3, text: string, color: Color3) -> (),
}

local RED = Color3.fromRGB(255, 92, 92)
local GREEN = Color3.fromRGB(96, 235, 130)
local BLUE = Color3.fromRGB(90, 160, 255)
local YELLOW = Color3.fromRGB(255, 214, 80)
local PURPLE = Color3.fromRGB(205, 130, 255)
local WHITE = Color3.fromRGB(240, 244, 248)

local NEAR_RADIUS = 45
local NEAR_REFRESH_SECONDS = 0.5
local MAX_NEAR = 250
-- Studs of arrow per stud per second, and per stud per second squared.
local VELOCITY_SCALE = 0.15
local ACCELERATION_SCALE = 0.08

local visuals: { Visual } = {
	{ id = "mass", label = "Center of mass", group = "Car" },
	{ id = "axes", label = "Orientation", group = "Car" },
	{ id = "velocity", label = "Velocity", group = "Car" },
	{ id = "acceleration", label = "Acceleration", group = "Car" },
	{ id = "speed", label = "Speed", group = "Car" },
	{ id = "body", label = "Body geometry", group = "Car" },
	{ id = "rays", label = "Wheel raycasts", group = "Wheels" },
	{ id = "contact", label = "Ground contact", group = "Wheels" },
	{ id = "normals", label = "Contact normals", group = "Wheels" },
	{ id = "suspension", label = "Suspension travel", group = "Wheels" },
	{ id = "proxies", label = "COL_ hulls", group = "World, nearby" },
	{ id = "solids", label = "Collision boundaries", group = "World, nearby" },
	{ id = "groups", label = "Collision groups", group = "World, nearby" },
	{ id = "ramps", label = "Drive-on surfaces", group = "World, nearby" },
	{ id = "prompts", label = "Prompt distances", group = "World, nearby" },
	{ id = "zones", label = "Keep-clear zones", group = "Garage" },
	{ id = "rooms", label = "Room boundaries", group = "Garage" },
}

local isOn: { [string]: boolean? } = {}
local folder: Folder? = nil
local connection: RBXScriptConnection? = nil
local fixed: WireframeHandleAdornment

local Visualizers = {}

local function drawBox(
	adornment: WireframeHandleAdornment,
	frame: CFrame,
	size: Vector3,
	color: Color3
)
	local half = size / 2
	local corners: { Vector3 } = {}
	for _, y in { -1, 1 } do
		for _, corner in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			table.insert(
				corners,
				frame * Vector3.new(half.X * corner[1], half.Y * y, half.Z * corner[2])
			)
		end
	end
	local ends: { any } = {}
	for index = 1, 4 do
		local following = index % 4 + 1
		for _, corner in { index, following, index + 4, following + 4, index, index + 4 } do
			table.insert(ends, corners[corner])
		end
	end
	adornment.Color3 = color
	adornment:AddLines(ends)
end

local function penFor(adornment: WireframeHandleAdornment): Pen
	local function line(from: Vector3, to: Vector3, color: Color3)
		adornment.Color3 = color
		adornment:AddLine(from, to)
	end
	return {
		line = line,
		arrow = function(from, along, color)
			if along.Magnitude < 0.05 then
				return
			end
			local tip = from + along
			line(from, tip, color)
			local across = if math.abs(along.Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
			local side = along:Cross(across).Unit
			local barb = math.min(along.Magnitude * 0.25, 0.8)
			for _, sign in { 1, -1 } do
				line(tip, tip - along.Unit * barb + side * barb * 0.5 * sign, color)
			end
		end,
		box = function(frame, size, color)
			drawBox(adornment, frame, size, color)
		end,
		text = function(at, text, color)
			adornment.Color3 = color
			adornment:AddText(at, text, 15)
		end,
	}
end

local function drawWheels(pen: Pen, car: Telemetry.Car)
	local simulator = car.simulator
	local definition = VehicleAppearance.getDefinition(car.model)
	if not simulator or not definition then
		return
	end
	local frame = car.root.CFrame
	local radius = definition.dimensions.wheelDiameter / 2
	for _, wheel in simulator.wheels do
		local center = frame * wheel.center
		local hit = wheel.contact
		if isOn.rays then
			local reach = radius - wheel.compression
			local bottom = if hit then hit.Position else center - frame.UpVector * reach
			pen.line(center, bottom, if hit then GREEN else RED)
		end
		if isOn.contact and hit then
			local tint = if wheel.isSliding then YELLOW else GREEN
			pen.line(hit.Position - Vector3.xAxis, hit.Position + Vector3.xAxis, tint)
			pen.line(hit.Position - Vector3.zAxis, hit.Position + Vector3.zAxis, tint)
		end
		if isOn.normals and hit then
			pen.arrow(hit.Position, hit.Normal * 3, BLUE)
		end
		if isOn.suspension then
			-- Beside the wheel: up when compressed, down when drooping.
			local base = center + frame.RightVector * (math.sign(wheel.center.X) * 1.5)
			local tint = if wheel.compression >= 0 then YELLOW else PURPLE
			pen.line(base, base + frame.UpVector * wheel.compression * 2, tint)
			pen.text(base + Vector3.yAxis * 2, string.format("%.2f", wheel.compression), tint)
		end
	end
end

local function drawCar(pen: Pen)
	local car = Telemetry.car()
	if not car then
		return
	end
	local root = car.root
	local center = root.AssemblyCenterOfMass
	local frame = root.CFrame
	if isOn.mass then
		for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
			pen.line(center - axis, center + axis, YELLOW)
		end
	end
	if isOn.axes then
		pen.arrow(frame.Position, frame.RightVector * 5, RED)
		pen.arrow(frame.Position, frame.UpVector * 5, GREEN)
		pen.arrow(frame.Position, frame.LookVector * 10, BLUE)
	end
	if isOn.velocity then
		pen.arrow(center, root.AssemblyLinearVelocity * VELOCITY_SCALE, GREEN)
	end
	if isOn.acceleration then
		pen.arrow(center, car.acceleration * ACCELERATION_SCALE, PURPLE)
	end
	if isOn.speed then
		local text = string.format("%.0f studs/s", car.speed)
		pen.text(frame.Position + Vector3.yAxis * 6, text, WHITE)
	end
	if isOn.body then
		for _, part in car.model:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				pen.box(part.CFrame, part.Size, WHITE)
			end
		end
	end
	drawWheels(pen, car)
end

-- The same color for a collision group every time.
local function groupColor(name: string): Color3
	if name == "Default" then
		return WHITE
	end
	local hue = 0
	for index = 1, #name do
		hue = (hue * 31 + string.byte(name, index)) % 360
	end
	return Color3.fromHSV(hue / 360, 0.7, 1)
end

-- Structural columns are also called COL_, so a hull counts only inside its proxy model.
local function isProxy(part: BasePart): boolean
	local parent = part.Parent
	return parent ~= nil
		and string.find(part.Name, "^COL_") ~= nil
		and string.find(parent.Name, "^COL_") ~= nil
end

local function partColor(part: BasePart): Color3?
	if isOn.ramps and part.CollisionGroup == "DriveSurface" then
		return GREEN
	elseif isOn.proxies and isProxy(part) then
		return YELLOW
	elseif isOn.groups then
		return groupColor(part.CollisionGroup)
	elseif isOn.solids then
		return BLUE
	end
	return nil
end

local function drawNear(pen: Pen)
	local at = Telemetry.frame().Position
	if isOn.proxies or isOn.solids or isOn.groups or isOn.ramps then
		local parameters = OverlapParams.new()
		local character = Players.LocalPlayer.Character
		if character then
			parameters.FilterDescendantsInstances = { character }
		end
		local drawn = 0
		for _, part in Workspace:GetPartBoundsInRadius(at, NEAR_RADIUS, parameters) do
			local color = if part.CanCollide then partColor(part) else nil
			if color then
				pen.box(part.CFrame, part.Size, color)
				drawn += 1
				if drawn >= MAX_NEAR then
					break
				end
			end
		end
	end
	if isOn.prompts then
		for _, near in Visualizers.promptsNear(at, NEAR_RADIUS) do
			local reach = near.prompt.MaxActivationDistance
			local last = near.position + Vector3.xAxis * reach
			for step = 1, 16 do
				local angle = step / 16 * 2 * math.pi
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local following = near.position + out * reach
				pen.line(last, following, PURPLE)
				last = following
			end
			pen.text(
				near.position,
				string.format("%s (%.0f)", near.prompt.ActionText, reach),
				PURPLE
			)
		end
	end
end

local function drawFixed(pen: Pen)
	local garage = Workspace:FindFirstChild("Garage")
	if not garage or not (isOn.zones or isOn.rooms) then
		return
	end
	local origin = (garage :: Model):GetPivot()
	local layout = require(ReplicatedStorage.Garage.GarageLayout) :: any
	local function at(value: { number }): Vector3
		return Vector3.new(value[1], value[2], value[3])
	end
	if isOn.zones then
		for _, zone in layout.clearances do
			local size = at(zone.size)
			local middle = at(zone.position) + Vector3.yAxis * size.Y / 2
			pen.box(origin * CFrame.new(middle), size, GREEN)
			pen.text(origin * middle, zone.name, GREEN)
		end
	end
	if isOn.rooms then
		for _, room in layout.rooms do
			local low, high = at(room.min), at(room.max)
			pen.box(origin * CFrame.new((low + high) / 2), high - low, BLUE)
		end
	end
end

-- Prompts in use within `radius`, nearest first.
function Visualizers.promptsNear(position: Vector3, radius: number): { NearPrompt }
	local found: { NearPrompt } = {}
	local function look(parent: Instance?)
		if not parent then
			return
		end
		for _, item in parent:GetDescendants() do
			if item:IsA("ProximityPrompt") and item.Enabled then
				local holder = item.Parent
				local at: Vector3? = nil
				if holder and holder:IsA("Attachment") then
					at = holder.WorldPosition
				elseif holder and holder:IsA("PVInstance") then
					at = holder:GetPivot().Position
				end
				local distance = if at then (at - position).Magnitude else math.huge
				if at and distance <= radius then
					table.insert(found, { prompt = item, position = at, distance = distance })
				end
			end
		end
	end
	local garage = Workspace:FindFirstChild("Garage")
	look(garage and garage:FindFirstChild("Prompts"))
	look(Workspace:FindFirstChild("Vehicles"))
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	return found
end

local function makeAdornment(name: string, parent: Instance): WireframeHandleAdornment
	local adornment = Instance.new("WireframeHandleAdornment")
	adornment.Name = name
	adornment.Adornee = Workspace.Terrain
	adornment.AlwaysOnTop = true
	adornment.Thickness = 2
	adornment.Parent = parent
	return adornment
end

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function start()
	local holder = Instance.new("Folder")
	holder.Name = "DevVisuals"
	holder.Parent = Workspace
	folder = holder
	fixed = makeAdornment("Fixed", holder)
	local live, near = makeAdornment("Live", holder), makeAdornment("Near", holder)
	local livePen, nearPen = penFor(live), penFor(near)
	local sinceNear = math.huge
	connection = RunService.PreRender:Connect(function(deltaTime: number)
		live:Clear()
		drawCar(livePen)
		sinceNear += deltaTime
		if sinceNear >= NEAR_REFRESH_SECONDS then
			sinceNear = 0
			near:Clear()
			drawNear(nearPen)
		end
	end)
end

function Visualizers.list(): { Visual }
	return visuals
end

function Visualizers.isOn(id: string): boolean
	return isOn[id] == true
end

function Visualizers.set(id: string, value: boolean)
	isOn[id] = if value then true else nil
	if next(isOn) == nil then
		stop()
		return
	end
	if not folder then
		start()
	end
	fixed:Clear()
	drawFixed(penFor(fixed))
end

function Visualizers.clear()
	table.clear(isOn)
	stop()
end

return Visualizers
