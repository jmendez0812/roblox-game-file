--[[
	Runs the player's driving session: simulates their car, and connects it to the input, camera,
	wheels and dashboard.

	The server decides who drives. A session starts when the player's own car names them in its
	driver attribute, and ends when it no longer does, however that happened.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DriveRules = require(ReplicatedStorage.Shared.Driving.DriveRules)
local HandlingConfig = require(ReplicatedStorage.Shared.Config.HandlingConfig)
local TuningRules = require(ReplicatedStorage.Shared.DevTools.TuningRules)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleAppearance = require(ReplicatedStorage.Shared.Vehicles.VehicleAppearance)
local VehicleSimulator = require(ReplicatedStorage.Shared.Driving.VehicleSimulator)
local CharacterControls = require("./CharacterControls")
local CustomizationController = require("./CustomizationController")
local DrivingCamera = require("./DrivingCamera")
local DrivingHud = require("../UI/DrivingHud")
local DrivingInput = require("./DrivingInput")
local RemoteClient = require("../Network/RemoteClient")
local VehicleController = require("./VehicleController")
local WheelAnimator = require("./WheelAnimator")

local ERROR_MESSAGES: { [string]: string } = {
	TooFast = "Slow down before getting out.",
	NoRoom = "There is no room to get out here. Move the car first.",
	NoResetSpace = "There is no clear place to reset the car. Try again shortly.",
	RateLimited = "Wait a moment before trying again.",
	NetworkError = "Connection problem. Please try again.",
	RemoteUnavailable = "Connection problem. Please try again.",
}

export type Session = {
	model: Model,
	simulator: VehicleSimulator.Simulator,
	connections: { RBXScriptConnection },
}

local session: Session? = nil
local hud: DrivingHud.DrivingHud
local ownConnection: RBXScriptConnection? = nil
local isRequesting = false

local DrivingController = {}

local function request(remote: string): Types.RemoteResult<any>
	if isRequesting then
		return { ok = false, error = "Busy" }
	end
	isRequesting = true
	local result = RemoteClient.invoke(remote)
	isRequesting = false
	-- Not driving means the session is already ending, which needs no message.
	if not result.ok and result.error ~= "NotDriving" then
		hud.setMessage(ERROR_MESSAGES[result.error] or "Something went wrong. Please try again.")
	end
	return result
end

-- Stands the player where the server found room for them.
local function standAt(character: Model?, spot: Types.ExitSpot)
	local player = Players.LocalPlayer
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local characterRoot = humanoid and humanoid.RootPart
	if not character or not humanoid or not characterRoot then
		return
	end
	-- Wait for the authoritative seat release to replicate before moving the client-owned character.
	-- A fixed delay can expire before a high-latency client receives that state.
	while humanoid.SeatPart do
		if player.Character ~= character or humanoid.Health <= 0 then
			return
		end
		task.wait()
	end
	if player.Character ~= character or humanoid.Health <= 0 then
		return
	end
	local position = Vector3.new(spot.x, spot.y, spot.z)
	characterRoot.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAlong(position, Vector3.new(spot.facingX, 0, spot.facingZ)))
end

-- Asks to get out. The server refuses at speed, or where there is no room to stand.
function DrivingController.leave(): Types.RemoteResult<Types.ExitSpot>
	local character = Players.LocalPlayer.Character
	local result = request("LeaveVehicle")
	if result.ok then
		standAt(character, result.value)
	end
	return result
end

local function onCommand(command: DrivingInput.Command)
	if command == "Exit" then
		DrivingController.leave()
	elseif command == "Reset" then
		request("ResetVehicle")
	elseif command == "CameraDistance" then
		DrivingCamera.nextDistance()
	else
		DrivingCamera.center()
	end
end

local function stopSession()
	local active = session
	if not active then
		return
	end
	session = nil
	for _, connection in active.connections do
		connection:Disconnect()
	end
	DrivingInput.stop()
	DrivingCamera.stop()
	WheelAnimator.setOwn(active.model, nil)
	hud.setVisible(false)
	ProximityPromptService.Enabled = true
	CharacterControls.setEnabled(true)
	CustomizationController.setBlocked(false)
end

local function startSession(model: Model)
	stopSession()
	local definition = VehicleAppearance.getDefinition(model)
	local handling = definition and HandlingConfig[definition.id]
	local root = model.PrimaryPart
	if not definition or not handling or not root then
		return
	end

	local character = Players.LocalPlayer.Character
	local simulator = VehicleSimulator.new(model, definition, handling, { character })
	CustomizationController.setBlocked(true)
	-- Otherwise the garage offers its own prompts to a driver passing by.
	ProximityPromptService.Enabled = false
	CharacterControls.setEnabled(false)
	DrivingInput.start(onCommand)
	DrivingCamera.start(root)
	WheelAnimator.setOwn(model, simulator)
	hud.setLimits(DriveRules.toMph(handling.engine.maxSpeed), handling.engine.redlineRpm)
	hud.setVisible(true)

	-- Developers can change how their own car drives. Without such changes every value is 1.
	local function retune()
		local values = TuningRules.read(function(name)
			return model:GetAttribute(name)
		end)
		simulator.retune(TuningRules.apply(handling, values), values.climbAssist)
	end
	retune()

	session = {
		model = model,
		simulator = simulator,
		connections = {
			model.AttributeChanged:Connect(function(name)
				if TuningRules.isAttribute(name) then
					retune()
				end
			end),
			RunService.PreSimulation:Connect(function(deltaTime)
				-- The server anchors the car while it resets it.
				if not root.Anchored and root:IsDescendantOf(Workspace) then
					simulator.step(DrivingInput.read(), deltaTime)
				end
			end),
			RunService.PreRender:Connect(function()
				hud.render({
					mph = DriveRules.toMph(DriveRules.groundSpeed(root.AssemblyLinearVelocity)),
					rpm = simulator.rpm,
					label = simulator.label,
					gear = simulator.gear,
					handbrake = DrivingInput.read().handbrake,
				})
			end),
		},
	}
end

local function onDriverChanged(model: Model)
	if model:GetAttribute(Constants.DRIVER_ATTRIBUTE) == Players.LocalPlayer.UserId then
		startSession(model)
	else
		stopSession()
	end
end

-- Only the owner may drive a car, so nobody else needs to see its prompt.
local function hideOtherPrompts()
	local vehiclesFolder = Workspace:WaitForChild(Constants.VEHICLES_FOLDER_NAME)
	local function check(instance: Instance)
		if instance:IsA("ProximityPrompt") then
			local vehicle = instance:FindFirstAncestorWhichIsA("Model")
			if vehicle and not VehicleController.isOwn(vehicle) then
				instance:Destroy()
			end
		end
	end
	vehiclesFolder.DescendantAdded:Connect(check)
	for _, descendant in vehiclesFolder:GetDescendants() do
		check(descendant)
	end
end

-- The car being driven and its simulation, or nil. For showing, not changing.
function DrivingController.getSession(): Session?
	return session
end

function DrivingController.start()
	hud = DrivingHud.new(Players.LocalPlayer:WaitForChild("PlayerGui"), onCommand)
	WheelAnimator.start()
	hideOtherPrompts()

	VehicleController.observeOwn(function(model)
		if ownConnection then
			ownConnection:Disconnect()
			ownConnection = nil
		end
		if model then
			ownConnection = model
				:GetAttributeChangedSignal(Constants.DRIVER_ATTRIBUTE)
				:Connect(function()
					onDriverChanged(model)
				end)
			onDriverChanged(model)
		else
			stopSession()
		end
	end)
end

return DrivingController
