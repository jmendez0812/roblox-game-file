--[[
	Tracks the local player's own vehicle and asks the server for a new one.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Types = require(ReplicatedStorage.Shared.Types)
local RemoteClient = require("../Network/RemoteClient")

type Observer = (model: Model?) -> ()

local vehiclesFolder = Workspace:WaitForChild(Constants.VEHICLES_FOLDER_NAME)
local ownModel: Model? = nil
local observers: { Observer } = {}
local hideConnection: RBXScriptConnection? = nil

local VehicleController = {}

local function setOwnModel(model: Model?)
	ownModel = model
	for _, observer in observers do
		observer(model)
	end
end

function VehicleController.isOwn(instance: Instance): boolean
	return instance:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId
end

local function setLocallyHidden(vehicle: Instance, hidden: boolean)
	for _, part in vehicle:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

function VehicleController.getOwn(): Model?
	return ownModel
end

-- Calls `observer` now and whenever the player's vehicle appears or disappears.
function VehicleController.observeOwn(observer: Observer)
	table.insert(observers, observer)
	observer(ownModel)
end

function VehicleController.requestSpawn(vehicleId: string): Types.RemoteResult<any>
	return RemoteClient.invoke("SpawnVehicle", vehicleId)
end

-- Hides other players' vehicles on this screen only, so they cannot block the camera.
function VehicleController.setOthersHidden(hidden: boolean)
	if hideConnection then
		hideConnection:Disconnect()
		hideConnection = nil
	end
	for _, vehicle in vehiclesFolder:GetChildren() do
		if not VehicleController.isOwn(vehicle) then
			setLocallyHidden(vehicle, hidden)
		end
	end
	if hidden then
		-- Covers new vehicles, and parts another player fits in the meantime.
		hideConnection = vehiclesFolder.DescendantAdded:Connect(function(descendant)
			local vehicle = descendant:FindFirstAncestorWhichIsA("Model")
			if descendant:IsA("BasePart") and vehicle and not VehicleController.isOwn(vehicle) then
				descendant.LocalTransparencyModifier = 1
			end
		end)
	end
end

function VehicleController.start()
	local function onAdded(child: Instance)
		if child:IsA("Model") and VehicleController.isOwn(child) then
			setOwnModel(child)
		end
	end

	vehiclesFolder.ChildAdded:Connect(onAdded)
	vehiclesFolder.ChildRemoved:Connect(function(child)
		if child == ownModel then
			setOwnModel(nil)
		end
	end)
	for _, child in vehiclesFolder:GetChildren() do
		onAdded(child)
	end
end

return VehicleController
