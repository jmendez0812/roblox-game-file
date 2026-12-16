--[[
	Small live readings in the corner of a developer's screen, in groups that switch on separately. It
	stays up with the panel closed, so it can be read while driving.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local DriveRules = require(Shared.Driving.DriveRules)
local DrivingConfig = require(Shared.Config.DrivingConfig)
local TuningRules = require(Shared.DevTools.TuningRules)
local DevClient = require("./DevClient")
local Elements = require("../UI/Elements")
local Telemetry = require("./Telemetry")
local ToolkitUi = require("./ToolkitUi")
local Visualizers = require("./Visualizers")

type Values = { [string]: string }
type Group = { id: string, label: string, names: { string }, read: () -> Values }

local REFRESH_SECONDS = 0.1
local SERVER_SECONDS = 1
local WIDTH = 290
local PROMPT_RADIUS = 40

-- The server's last answer, refreshed only while it is shown.
local server: { [string]: number } = {}
local serverProblem: string? = nil

local function vector(value: Vector3): string
	return string.format("%.1f, %.1f, %.1f", value.X, value.Y, value.Z)
end

local function readVehicle(): Values
	local car = Telemetry.car()
	if not car then
		return { Car = "None out" }
	end
	local simulator = car.simulator
	local gear = "Parked"
	if simulator then
		gear = string.format("%s%d, %d rpm", simulator.label, simulator.gear, simulator.rpm)
	end
	return {
		Car = car.name,
		Speed = string.format("%.0f studs/s, %d mph", car.speed, DriveRules.toMph(car.speed)),
		Velocity = vector(car.root.AssemblyLinearVelocity),
		Acceleration = string.format("%.0f studs/s2", car.acceleration.Magnitude),
		Position = vector(car.model:GetPivot().Position),
		Gear = gear,
	}
end

local function readWheels(): Values
	local car = Telemetry.car()
	local simulator = car and car.simulator
	if not simulator then
		return { Grounded = "Needs a driven car" }
	end
	local values: Values = { Grounded = `{simulator.groundedWheels} of {#simulator.wheels}` }
	for _, wheel in simulator.wheels do
		local state = "grip"
		if not wheel.isGrounded then
			state = "in the air"
		elseif wheel.isSliding then
			state = "sliding"
		end
		values[wheel.name] = string.format("%s, %+.2f", state, wheel.compression)
	end
	return values
end

local function readInteraction(): Values
	local prompts = Visualizers.promptsNear(Telemetry.frame().Position, PROMPT_RADIUS)
	local values: Values = { Nearest = "None", Nearby = `{#prompts} within {PROMPT_RADIUS} studs` }
	local nearest = prompts[1]
	if nearest then
		local prompt = nearest.prompt
		values.Nearest = prompt.ActionText
		values.Target = prompt.ObjectText
		values.Distance =
			string.format("%.1f, works within %.0f", nearest.distance, prompt.MaxActivationDistance)
	end
	return values
end

local function readCollision(): Values
	local car = Telemetry.car()
	if not car then
		return { Touching = "No car" }
	end
	local seen: { [string]: boolean } = {}
	local names: { string } = {}
	for _, part in car.root:GetTouchingParts() do
		if part.CanCollide and not part:IsDescendantOf(car.model) and not seen[part.Name] then
			seen[part.Name] = true
			table.insert(names, `{part.Name} ({part.CollisionGroup})`)
		end
	end
	local contact = if car.simulator then car.simulator.wheels[1].contact else nil
	local surface = if contact then contact.Instance :: BasePart else nil
	return {
		Touching = if #names > 0 then table.concat(names, ", ") else "Nothing",
		["Body group"] = car.root.CollisionGroup,
		["Under wheel 1"] = if surface then `{surface.Name} ({surface.CollisionGroup})` else "-",
	}
end

local function readTuning(): Values
	local car = Telemetry.car()
	local values = TuningRules.read(function(name)
		return if car then car.model:GetAttribute(name) else nil
	end)
	local changed: { string } = {}
	for key, value in values do
		if value ~= 1 then
			table.insert(changed, string.format("%s %.2f", key, value))
		end
	end
	table.sort(changed)
	return {
		State = Telemetry.activity(),
		["Climb assist"] = string.format(
			"%.0f%%, none above %.0f studs/s",
			DrivingConfig.climbAssist * values.climbAssist * 100,
			DrivingConfig.climbAssistSpeed
		),
		Gravity = string.format("%.0f", Workspace.Gravity),
		Tuned = if #changed > 0 then table.concat(changed, ", ") else "Nothing",
	}
end

local function readClient(): Values
	return {
		FPS = string.format("%.0f", Telemetry.fps()),
		Frame = string.format("%.1f ms", Telemetry.frameMs()),
		["Render CPU"] = string.format("%.1f ms", Stats.RenderCPUFrameTime * 1000),
		["Render GPU"] = string.format("%.1f ms", Stats.RenderGPUFrameTime * 1000),
		Physics = string.format("%.2f ms", Stats.PhysicsStepTime * 1000),
		Ping = string.format("%.0f ms", Telemetry.pingMs()),
		Memory = string.format("%.0f MB", Telemetry.memoryMb()),
		Instances = tostring(Stats.InstanceCount),
		["Draw calls"] = tostring(Stats.SceneDrawcallCount),
		Triangles = tostring(Stats.SceneTriangleCount),
		Quality = Telemetry.quality(),
	}
end

local function readServer(): Values
	if serverProblem then
		return { ["Physics rate"] = serverProblem }
	elseif not server.physicsFps then
		return { ["Physics rate"] = "Waiting..." }
	end
	return {
		["Physics rate"] = string.format("%.0f per second", server.physicsFps),
		Heartbeat = string.format("%.2f ms", server.heartbeatMs),
		Physics = string.format("%.2f ms", server.physicsMs),
		Memory = string.format("%.0f MB", server.memoryMb),
		Parts = string.format("%d, %d are meshes", server.parts, server.meshParts),
		["Moving parts"] = tostring(server.movingParts),
		Contacts = tostring(server.contacts),
		Network = string.format("%.0f out, %.0f in KB/s", server.sendKbps, server.receiveKbps),
		Vehicles = tostring(server.vehicles),
		Players = tostring(server.players),
	}
end

local groups: { Group } = {
	{
		id = "vehicle",
		label = "Vehicle",
		names = { "Car", "Speed", "Velocity", "Acceleration", "Position", "Gear" },
		read = readVehicle,
	},
	{
		id = "wheels",
		label = "Wheels",
		names = {
			"Grounded",
			"FrontLeftWheel",
			"FrontRightWheel",
			"RearLeftWheel",
			"RearRightWheel",
		},
		read = readWheels,
	},
	{
		id = "interaction",
		label = "Interaction",
		names = { "Nearest", "Target", "Distance", "Nearby" },
		read = readInteraction,
	},
	{
		id = "collision",
		label = "Collision",
		names = { "Touching", "Body group", "Under wheel 1" },
		read = readCollision,
	},
	{
		id = "tuning",
		label = "State and tuning",
		names = { "State", "Climb assist", "Gravity", "Tuned" },
		read = readTuning,
	},
	{
		id = "client",
		label = "This device",
		names = {
			"FPS",
			"Frame",
			"Render CPU",
			"Render GPU",
			"Physics",
			"Ping",
			"Memory",
			"Instances",
			"Draw calls",
			"Triangles",
			"Quality",
		},
		read = readClient,
	},
	{
		id = "server",
		label = "Server",
		names = {
			"Physics rate",
			"Heartbeat",
			"Physics",
			"Memory",
			"Parts",
			"Moving parts",
			"Contacts",
			"Network",
			"Vehicles",
			"Players",
		},
		read = readServer,
	},
}

local frames: { [string]: Frame } = {}
local readings: { [string]: ToolkitUi.Readings } = {}
local screen: ScreenGui? = nil
local connection: RBXScriptConnection? = nil
local isPolling = false

local DiagnosticOverlay = {}

local function isShown(id: string): boolean
	local frame: Frame? = frames[id]
	return frame ~= nil and frame.Visible
end

local function pollServer()
	if isPolling then
		return
	end
	isPolling = true
	while isShown("server") do
		local result = DevClient.call("serverStats")
		if result.ok then
			server, serverProblem = result.value, nil
		else
			serverProblem = DevClient.explain(result.error)
		end
		task.wait(SERVER_SECONDS)
	end
	isPolling = false
end

local function refresh()
	for _, group in groups do
		if isShown(group.id) then
			local values = group.read()
			for _, name in group.names do
				readings[group.id].set(name, values[name] or "-")
			end
		end
	end
end

local function build()
	local gui = ToolkitUi.screen("DevOverlay", 40)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	local holder = Elements.create("Frame", {
		Name = "Groups",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -16),
		Parent = gui,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Wraps = true,
		}),
	})
	for index, group in groups do
		local frame = ToolkitUi.glass(group.id, holder)
		-- Clicks and camera drags go through it.
		frame.Active = false
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.LayoutOrder = index
		frame.Size = UDim2.fromOffset(WIDTH, 0)
		frame.Visible = false
		Elements.padding(8).Parent = frame
		Elements.create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
		Elements.label({
			Name = "Heading",
			Font = Elements.Fonts.strong,
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 18),
			Text = group.label,
			TextColor3 = Elements.Colors.accent,
			TextSize = 14,
			Parent = frame,
		})
		frames[group.id] = frame
		readings[group.id] = ToolkitUi.readings(frame, group.names, 13)
	end
	local elapsed = 0
	connection = RunService.PreRender:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= REFRESH_SECONDS then
			elapsed = 0
			refresh()
		end
	end)
end

-- Stops measuring once nothing is shown.
local function removeIfEmpty()
	for _, frame in frames do
		if frame.Visible then
			return
		end
	end
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if screen then
		screen:Destroy()
		screen = nil
	end
	table.clear(frames)
	table.clear(readings)
end

function DiagnosticOverlay.list(): { { id: string, label: string } }
	local list = {}
	for _, group in groups do
		table.insert(list, { id = group.id, label = group.label })
	end
	return list
end

function DiagnosticOverlay.isOn(id: string): boolean
	return isShown(id)
end

function DiagnosticOverlay.set(id: string, isVisible: boolean)
	if not screen then
		build()
	end
	frames[id].Visible = isVisible
	if id == "server" and isVisible then
		task.spawn(pollServer)
	end
	removeIfEmpty()
end

return DiagnosticOverlay
