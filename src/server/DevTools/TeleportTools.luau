--[[
	The places developers can go to, and moving them or their car there safely.

	No place is typed in here. Garage places come from the generated GarageLayout, and track places
	from the markers the track's generator leaves in Workspace.TestTrack.Locations.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)
local Types = require(ReplicatedStorage.Shared.Types)
local DrivingService = require("../Services/DrivingService")
local VehicleService = require("../Services/VehicleService")

export type Place = {
	id: string,
	label: string,
	group: string,
	allowsCar: boolean,
	frame: CFrame, -- on the ground, facing the way to look or drive
}
type Offset = { right: number, forward: number }

local GATE_INSET = 14
-- How far before a ramp to stand, so there is room to drive up to it.
local RAMP_APPROACH = 16
local STREAM_SECONDS = 5
local STAND_UP_SECONDS = 1
local DEPTH = 60

local places: { Place } = {}

-- Positions around a spot, nearest first.
local function ring(reach: number, step: number): { Offset }
	local offsets: { Offset } = {}
	for right = -reach, reach, step do
		for forward = -reach, reach, step do
			table.insert(offsets, { right = right, forward = forward })
		end
	end
	table.sort(offsets, function(a, b)
		local near, far = a.right ^ 2 + a.forward ^ 2, b.right ^ 2 + b.forward ^ 2
		if near ~= far then
			return near < far
		end
		return if a.right ~= b.right then a.right < b.right else a.forward < b.forward
	end)
	return offsets
end

local CAR_OFFSETS = ring(28, 4)
local FOOT_OFFSETS = ring(16, 2)

local TeleportTools = {}

local function toVector(value: { number }): Vector3
	return Vector3.new(value[1], value[2], value[3])
end

local function addGarage()
	local layout = require(ReplicatedStorage.Garage.GarageLayout) :: any
	local origin = (Workspace.Garage :: Model):GetPivot()
	local function add(id: string, label: string, at: Vector3, facing: Vector3, allowsCar: boolean)
		table.insert(places, {
			id = `garage.{id}`,
			label = label,
			group = "Garage",
			allowsCar = DrivingConfig.enabled and allowsCar,
			frame = origin * CFrame.lookAlong(at, facing),
		})
	end
	local north = -Vector3.zAxis

	local middles: { [string]: Vector3 } = {}
	for _, room in layout.rooms do
		local low, high = toVector(room.min), toVector(room.max)
		middles[room.id] = Vector3.new((low.X + high.X) / 2, 0, (low.Z + high.Z) / 2)
	end
	add("concourse", "Entry Concourse", middles.Concourse, north, true)
	add("lobby", "Main Garage Center", toVector(layout.anchors.LobbyCenter.position), north, true)
	for _, reserve in layout.reserves do
		if reserve.name == "RES_Mezzanine" then
			-- A car would not fit up there, and could not get down.
			add("mezzanine", "Mezzanine Catwalk", toVector(reserve.position), north, false)
		end
	end
	for _, room in layout.rooms do
		if room.kind == "wing" then
			-- Facing the lobby, which is the way back out.
			local toLobby = if middles[room.id].X < 0 then Vector3.xAxis else -Vector3.xAxis
			add(string.lower(room.id), room.name, middles[room.id], toLobby, true)
		end
	end

	-- The furniture that cars drive onto is where they have got stuck, so each kind has a place.
	for _, kind in DrivingConfig.driveOnProps do
		for _, prop in layout.props do
			if prop.prop == kind then
				local center, size = toVector(prop.center), toVector(prop.size)
				local isWide = size.X > size.Z
				local axis = if isWide then Vector3.xAxis else Vector3.zAxis
				local reach = (if isWide then size.X else size.Z) / 2 + RAMP_APPROACH
				local middle = middles[prop.room] or Vector3.zero
				-- The dyno and the rack face an outer door. The others are easier from the room's middle.
				for _, opening in layout.openings do
					if opening.name == prop.door then
						middle = toVector(opening.position)
					end
				end
				local side = if (middle - center):Dot(axis) >= 0 then 1 else -1
				local at = Vector3.new(center.X, 0, center.Z) + axis * side * reach
				local label = string.gsub(kind, "(%l)(%u)", "%1 %2")
				add(string.lower(kind), `{label} ramp`, at, -axis * side, true)
				break
			end
		end
	end

	if not DrivingConfig.enabled then
		return
	end
	local gate = layout.anchors.TrackLink
	local out = toVector(gate.forward)
	add("gate", "Track Gate", toVector(gate.position) - out * GATE_INSET, out, true)
	places[#places].group = "Track"
end

local function addTrack()
	local points = Workspace.TestTrack.Locations:GetChildren()
	table.sort(points, function(a, b)
		return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
	end)
	for _, point in points do
		table.insert(places, {
			id = `track.{point.Name}`,
			label = point:GetAttribute("Label") :: string,
			group = "Track",
			allowsCar = true,
			frame = (point :: BasePart).CFrame,
		})
	end
end

function TeleportTools.list(): { Place }
	return places
end

function TeleportTools.find(id: unknown): Place?
	for _, place in places do
		if place.id == id then
			return place
		end
	end
	return nil
end

-- The name of the room or track section a position is in.
function TeleportTools.describe(position: Vector3): string
	local layout = require(ReplicatedStorage.Garage.GarageLayout) :: any
	local at = (Workspace.Garage :: Model):GetPivot():PointToObjectSpace(position)
	local room = PlaceRules.roomAt(layout.rooms, at.X, at.Y, at.Z)
	if room then
		return room.name
	end
	local nearest, distance = "Test track", math.huge
	for _, place in places do
		if place.group == "Track" then
			local away = (place.frame.Position - position).Magnitude
			if away < distance then
				nearest, distance = place.label, away
			end
		end
	end
	return `Outside, {math.round(distance)} studs from {nearest}`
end

-- The nearest spot to `target` with ground to stand on and nothing solid in the way.
local function findStanding(character: Model, target: CFrame): CFrame?
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = if DrivingConfig.enabled
		then { Workspace.Garage, Workspace.TestTrack }
		else { Workspace.Garage }
	ground.RespectCanCollide = true
	local solids = OverlapParams.new()
	solids.FilterDescendantsInstances = { character }
	solids.RespectCanCollide = true
	solids.MaxParts = 1

	local width = DrivingConfig.standWidth
	local size = Vector3.new(width, DrivingConfig.standTall, width)
	local facing = target.LookVector * Vector3.new(1, 0, 1)
	facing = if facing.Magnitude > 0.1 then facing.Unit else -Vector3.zAxis
	local flat = CFrame.lookAlong(target.Position, facing)
	for _, offset in FOOT_OFFSETS do
		local from = flat * Vector3.new(offset.right, 3, -offset.forward)
		local hit = Workspace:Raycast(from, Vector3.new(0, -DEPTH, 0), ground)
		if hit and hit.Normal.Y > 0.7 then
			local stand = hit.Position + Vector3.yAxis * DrivingConfig.standHeight
			local frame = CFrame.lookAlong(stand, facing)
			if #Workspace:GetPartBoundsInBox(frame, size, solids) == 0 then
				return frame
			end
		end
	end
	return nil
end

function TeleportTools.moveCharacter(player: Player, target: CFrame): Types.RemoteResult<boolean>
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return { ok = false, error = "NoCharacter" }
	end
	local stand = findStanding(character, target)
	if not stand then
		return { ok = false, error = "NoRoom" }
	end
	if humanoid.SeatPart then
		-- The empty car rolls to a stop by itself.
		humanoid.Sit = false
		local deadline = os.clock() + STAND_UP_SECONDS
		while humanoid.SeatPart and os.clock() < deadline do
			task.wait()
		end
	end
	-- So the player does not arrive before the floor does.
	pcall(function()
		player:RequestStreamAroundAsync(stand.Position, STREAM_SECONDS)
	end)
	if character.Parent == nil then
		return { ok = false, error = "NoCharacter" }
	end
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(stand)
	return { ok = true, value = true }
end

-- Moves the player's car, and the player with it: in it if they were driving, or beside it.
function TeleportTools.moveCar(
	player: Player,
	target: CFrame,
	keepsSpeed: boolean
): Types.RemoteResult<boolean>
	if not DrivingConfig.enabled then
		return { ok = false, error = "Disabled" }
	end
	local vehicle = VehicleService.get(player)
	if not vehicle then
		return { ok = false, error = "NoVehicle" }
	end
	local wasDriven = DrivingService.isDriven(player)
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, STREAM_SECONDS)
	end)
	local moved = DrivingService.moveTo(player, target, CAR_OFFSETS, keepsSpeed)
	if not moved.ok or wasDriven then
		return moved
	end
	-- Beside the driver's door.
	local beside = vehicle.model:GetPivot() * CFrame.new(-7, 0, 0)
	return TeleportTools.moveCharacter(player, beside)
end

function TeleportTools.start()
	addGarage()
	if DrivingConfig.enabled then
		addTrack()
	end
end

return TeleportTools
