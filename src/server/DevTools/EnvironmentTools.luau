--[[
	Doors, time of day and lighting for the whole server, and putting them all back.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local StationaryGarage = require("../Services/StationaryGarage")
local Types = require(ReplicatedStorage.Shared.Types)

type Result = Types.RemoteResult<any>

local DOOR_SECONDS = 0.8
local DOOR_STATES = { "open", "closed", "rest" }
local TIMES: { [string]: number } =
	{ Dawn = 6.3, Noon = 12, Afternoon = 14.2, Sunset = 17.8, Night = 22 }
local PRESETS = { "showroom", "night" }
local NORMAL_PRESET = "showroom"

-- Loaded on first use, so a problem in the garage's modules cannot stop the toolkit from starting.
local function garageModule(name: string): any
	return (require)(ReplicatedStorage.Garage:FindFirstChild(name) :: any)
end

-- A door that is still moving when it is sent elsewhere would end up in the wrong place.
local moving: { [string]: boolean } = {}

local EnvironmentTools = {}

local function doorNames(): { string }
	local names: { string } = {}
	for _, door in garageModule("GarageLayout").doors do
		if DrivingConfig.enabled or not StationaryGarage.isExterior(door.name) then
			table.insert(names, door.name)
		end
	end
	return names
end

function EnvironmentTools.listDoors(): { string }
	return doorNames()
end

-- `name` is one door, or "all". The answer says how many doors moved.
function EnvironmentTools.setDoor(name: unknown, state: unknown): Result
	if type(state) ~= "string" or not table.find(DOOR_STATES, state) then
		return { ok = false, error = "InvalidDoorState" }
	end
	local all = doorNames()
	local chosen: { string } = if name == "all" then all else {}
	if type(name) == "string" and table.find(all, name) then
		chosen = { name :: string }
	end
	if #chosen == 0 then
		return { ok = false, error = "InvalidDoor" }
	end
	for _, door in chosen do
		if moving[door] then
			return { ok = false, error = "DoorIsMoving" }
		end
	end
	local doors = garageModule("GarageDoors")
	for _, door in chosen do
		moving[door] = true
		local succeeded, problem = pcall(doors.set, Workspace.Garage, door, state, DOOR_SECONDS)
		if not succeeded then
			moving[door] = nil
			return { ok = false, error = `DoorFailed: {problem}` }
		end
	end
	task.delay(DOOR_SECONDS + 0.2, function()
		for _, door in chosen do
			moving[door] = nil
		end
	end)
	return { ok = true, value = #chosen }
end

function EnvironmentTools.setTime(name: unknown): Result
	local clock = if type(name) == "string" then TIMES[name] else nil
	if not clock then
		return { ok = false, error = "InvalidTime" }
	end
	Lighting.ClockTime = clock
	return { ok = true, value = clock }
end

function EnvironmentTools.setLighting(preset: unknown): Result
	if type(preset) ~= "string" or not table.find(PRESETS, preset) then
		return { ok = false, error = "InvalidPreset" }
	end
	garageModule("GarageLighting").applyService(preset)
	return { ok = true, value = preset }
end

function EnvironmentTools.reset(): Result
	local lighting = EnvironmentTools.setLighting(NORMAL_PRESET)
	if not lighting.ok then
		return lighting
	end
	return EnvironmentTools.setDoor("all", "rest")
end

return EnvironmentTools
