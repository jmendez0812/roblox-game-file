--[[
	One place that measures this client and its own car, shared by the overlay, the visualizers, the
	flight recorder and the bug reporter, so they always agree.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VehicleAppearance = require(ReplicatedStorage.Shared.Vehicles.VehicleAppearance)
local VehicleSimulator = require(ReplicatedStorage.Shared.Driving.VehicleSimulator)
local DrivingController = require("../Controllers/DrivingController")
local DrivingInput = require("../Controllers/DrivingInput")
local VehicleController = require("../Controllers/VehicleController")

export type Car = {
	model: Model,
	root: BasePart,
	name: string,
	-- Only while this client drives it. The server simulates a parked car.
	simulator: VehicleSimulator.Simulator?,
	speed: number,
	acceleration: Vector3,
}

local SMOOTHING = 8

local fps, frameMs = 60, 16.7
local lastVelocity: Vector3? = nil
local lastRoot: BasePart? = nil
local acceleration = Vector3.zero
local isStarted = false

local Telemetry = {}

function Telemetry.fps(): number
	return fps
end

function Telemetry.frameMs(): number
	return frameMs
end

function Telemetry.pingMs(): number
	return Players.LocalPlayer:GetNetworkPing() * 1000
end

function Telemetry.car(): Car?
	local model = VehicleController.getOwn()
	local root = model and model.PrimaryPart
	if not model or not root then
		return nil
	end
	local session = DrivingController.getSession()
	local definition = VehicleAppearance.getDefinition(model)
	return {
		model = model,
		root = root,
		name = if definition then definition.displayName else model.Name,
		simulator = if session and session.model == model then session.simulator else nil,
		speed = root.AssemblyLinearVelocity.Magnitude,
		acceleration = acceleration,
	}
end

-- Where the player is: their character, which sits in the car while they drive.
function Telemetry.frame(): CFrame
	local character = Players.LocalPlayer.Character
	if character then
		return character:GetPivot()
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame else CFrame.identity
end

function Telemetry.activity(): string
	if DrivingController.getSession() then
		return "Driving"
	end
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Scriptable then
		return "Customizing"
	end
	return "On foot"
end

function Telemetry.device(): string
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Phone or tablet"
	elseif UserInputService.VREnabled then
		return "VR"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Console"
	end
	return "Computer"
end

function Telemetry.input(): string
	return UserInputService.PreferredInput.Name
end

-- The graphics level the player chose, or "Automatic".
function Telemetry.quality(): string
	return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name
end

function Telemetry.memoryMb(): number
	return Stats:GetTotalMemoryUsageMb()
end

-- One moment for the flight recorder, in the order of ReportRules.SAMPLE_FIELDS. `age` is filled in
-- when a report is made.
function Telemetry.sample(): { number }
	local position = Telemetry.frame().Position
	local car = Telemetry.car()
	local simulator = car and car.simulator
	local input = DrivingInput.read()
	return {
		os.clock(),
		position.X,
		position.Y,
		position.Z,
		if simulator and car then car.speed else 0,
		if simulator then simulator.groundedWheels else -1,
		input.throttle,
		input.brake,
		input.steer,
		fps,
	}
end

function Telemetry.start()
	if isStarted then
		return
	end
	isStarted = true
	RunService.PreRender:Connect(function(deltaTime: number)
		local blend = math.min(deltaTime * 2, 1)
		frameMs += (deltaTime * 1000 - frameMs) * blend
		fps = 1000 / math.max(frameMs, 0.01)

		local model = VehicleController.getOwn()
		local root = model and model.PrimaryPart
		if not root then
			lastVelocity, lastRoot = nil, nil
			acceleration = Vector3.zero
			return
		end
		local velocity = root.AssemblyLinearVelocity
		if lastVelocity and lastRoot == root and deltaTime > 0 then
			local now = (velocity - lastVelocity) / deltaTime
			acceleration = acceleration:Lerp(now, math.min(deltaTime * SMOOTHING, 1))
		end
		lastVelocity, lastRoot = velocity, root
	end)
end

return Telemetry
