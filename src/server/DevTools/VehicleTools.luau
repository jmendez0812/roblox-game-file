--[[
	What developers can do to their own car: bring out any car, swap it where it stands, tune it for
	this session, and put it right again. It never touches another player's car or saved data.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local BuildRules = require(Shared.Vehicles.BuildRules)
local DevToolsConfig = require(Shared.Config.DevToolsConfig)
local DrivingConfig = require(Shared.Config.DrivingConfig)
local TuningRules = require(Shared.DevTools.TuningRules)
local Types = require(Shared.Types)
local VehicleAppearance = require(Shared.Vehicles.VehicleAppearance)
local DrivingService = require("../Services/DrivingService")
local TeleportTools = require("./TeleportTools")
local VehicleService = require("../Services/VehicleService")

type Result = Types.RemoteResult<any>

local DONE: Result = { ok = true, value = true }
local NO_VEHICLE: Result = { ok = false, error = "NoVehicle" }

local normalGravity = Workspace.Gravity

local VehicleTools = {}

-- Brings a car out into a garage bay, replacing any other, whether or not the player owns it.
function VehicleTools.spawn(player: Player, vehicleId: unknown): Result
	if DrivingService.isDriven(player) then
		VehicleService.despawn(player)
	end
	return VehicleService.bringOut(player, vehicleId)
end

function VehicleTools.despawn(player: Player): Result
	if not VehicleService.get(player) then
		return NO_VEHICLE
	end
	VehicleService.despawn(player)
	return DONE
end

-- Replaces the player's car with `vehicleId` on the same spot, and puts them back behind the wheel
-- if they were driving. With the same car and its build, this also repairs it.
function VehicleTools.swap(player: Player, vehicleId: unknown, build: Types.VehicleBuild?): Result
	if not DrivingConfig.enabled then
		return VehicleService.bringOut(player, vehicleId)
	end
	local current = VehicleService.get(player)
	if not current then
		return VehicleService.bringOut(player, vehicleId)
	end
	local place = current.model:GetPivot()
	local wasDriven = DrivingService.isDriven(player)
	VehicleService.despawn(player)
	local spawned = VehicleService.bringOut(player, vehicleId)
	if not spawned.ok then
		return spawned
	end
	local fresh = VehicleService.get(player)
	if fresh and build then
		VehicleAppearance.apply(fresh.model, build)
	end
	local moved = DrivingService.moveTo(player, place, DrivingConfig.resetOffsets)
	if not moved.ok then
		return moved
	end
	if wasDriven then
		-- The seat of the old car has to let go first.
		task.wait(0.2)
		if not DrivingService.enter(player) then
			return { ok = false, error = "CouldNotEnter" }
		end
	end
	return DONE
end

-- A fresh copy of the same car with the same build, for a car whose parts broke or came loose.
-- There is no damage system, so there is nothing else to repair.
function VehicleTools.repair(player: Player): Result
	local current = VehicleService.get(player)
	if not current then
		return NO_VEHICLE
	end
	local build = VehicleAppearance.read(current.model)
	return VehicleTools.swap(player, current.definition.id, build)
end

-- Stands the car upright near where it is, or in the track's recovery area.
function VehicleTools.unflip(player: Player, toRecoveryArea: boolean): Result
	local current = VehicleService.get(player)
	if not current then
		return NO_VEHICLE
	end
	if DrivingService.isDriven(player) then
		return DrivingService.reset(player, toRecoveryArea)
	end
	local place = current.model:GetPivot()
	if toRecoveryArea then
		local recovery = TeleportTools.find("track.Recovery")
		place = if recovery then recovery.frame else place
	end
	return DrivingService.moveTo(player, place, DrivingConfig.resetOffsets)
end

-- Back to the factory paint, parts and stance.
function VehicleTools.resetBuild(player: Player): Result
	local current = VehicleService.get(player)
	if not current then
		return NO_VEHICLE
	end
	VehicleAppearance.apply(current.model, BuildRules.default(current.definition))
	return DONE
end

-- Changes one number for this server or this car only. Out-of-range values are moved into range.
function VehicleTools.tune(player: Player, key: unknown, value: unknown): Result
	local tunable = TuningRules.find(key)
	local amount = tunable and TuningRules.clamp(tunable, value)
	if not tunable or not amount then
		return { ok = false, error = "InvalidTuning" }
	end
	if tunable.key == "gravity" then
		Workspace.Gravity = normalGravity * amount
		return { ok = true, value = amount }
	end
	local current = VehicleService.get(player)
	if not current then
		return NO_VEHICLE
	end
	current.model:SetAttribute(
		TuningRules.attribute(tunable.key),
		if amount == 1 then nil else amount
	)
	DrivingService.refreshTuning(player)
	return { ok = true, value = amount }
end

function VehicleTools.resetTuning(player: Player): Result
	for _, tunable in DevToolsConfig.tunables do
		-- Without a car there is nothing but gravity to reset.
		if tunable.isShared or VehicleService.get(player) then
			VehicleTools.tune(player, tunable.key, 1)
		end
	end
	return DONE
end

-- The current values, where 1 is normal.
function VehicleTools.readTuning(player: Player): TuningRules.Values
	local current = VehicleService.get(player)
	local values = TuningRules.read(function(name)
		return if current then current.model:GetAttribute(name) else nil
	end)
	values.gravity = math.round(Workspace.Gravity / normalGravity * 100) / 100
	return values
end

return VehicleTools
