--[[
	Every developer command, by name. A client names one and the server runs it, or refuses: nothing a
	client sends is ever run as code, used as a path, or able to name another player.

	To add a command, add an entry here and describe it in docs/DEVELOPER_TOOLKIT.md. `argument` comes
	from the client, so treat it as untrusted even though the sender is a developer.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local DevToolsRules = require(ReplicatedStorage.Shared.DevTools.DevToolsRules)
local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)
local ReportRules = require(ReplicatedStorage.Shared.DevTools.ReportRules)
local Types = require(ReplicatedStorage.Shared.Types)
local MatchmakingService = require("../Services/MatchmakingService")
local DevPermissions = require("./DevPermissions")
local DevTests = require("./DevTests")
local EnvironmentTools = require("./EnvironmentTools")
local FeedbackService = require("./FeedbackService")
local ServerStats = require("./ServerStats")
local TeleportTools = require("./TeleportTools")
local VehicleTools = require("./VehicleTools")

type Result = Types.RemoteResult<any>
type Command = {
	run: (player: Player, argument: any) -> Result,
	feature: DevToolsRules.Feature?, -- also needs this switch
	isQuiet: boolean?, -- too frequent to log
}

-- A field of the argument, whatever the client sent.
local function field(argument: any, name: string): unknown
	return if type(argument) == "table" then argument[name] else nil
end

local function targetOf(argument: any): (CFrame?, boolean)
	local place = TeleportTools.find(field(argument, "place"))
	if place then
		return place.frame, place.allowsCar
	end
	local x, y, z = field(argument, "x"), field(argument, "y"), field(argument, "z")
	if PlaceRules.isUsable(x) and PlaceRules.isUsable(y) and PlaceRules.isUsable(z) then
		local yaw = field(argument, "yaw")
		local turn = if PlaceRules.isUsable(yaw) then math.rad(yaw :: number) else 0
		return CFrame.new(x :: number, y :: number, z :: number) * CFrame.Angles(0, turn, 0), true
	end
	return nil, false
end

local commands: { [string]: Command } = {
	places = {
		isQuiet = true,
		run = function()
			local list = {}
			for _, place in TeleportTools.list() do
				table.insert(list, {
					id = place.id,
					label = place.label,
					group = place.group,
					allowsCar = place.allowsCar,
				})
			end
			return { ok = true, value = list }
		end,
	},
	-- { place } or { x, y, z, yaw? }, with withCar? and keepSpeed?
	teleport = {
		run = function(player, argument)
			local target, allowsCar = targetOf(argument)
			if not target then
				return { ok = false, error = "InvalidPlace" }
			end
			if field(argument, "withCar") == true then
				if not allowsCar then
					return { ok = false, error = "NotForCars" }
				end
				return TeleportTools.moveCar(player, target, field(argument, "keepSpeed") == true)
			end
			return TeleportTools.moveCharacter(player, target)
		end,
	},

	-- { vehicle, place? }. Without a place it stands in a garage bay; "player" means where they are.
	spawnCar = {
		run = function(player, argument)
			local character = player.Character
			local here = character and character:GetPivot()
			local place = field(argument, "place")
			local target: CFrame? = nil
			if place == "player" then
				target = here
			elseif place ~= nil then
				local found = TeleportTools.find(place)
				if not found then
					return { ok = false, error = "InvalidPlace" }
				elseif not found.allowsCar then
					return { ok = false, error = "NotForCars" }
				end
				target = found.frame
			end
			local spawned = VehicleTools.spawn(player, field(argument, "vehicle"))
			if not spawned.ok or not target then
				return spawned
			end
			return TeleportTools.moveCar(player, target, false)
		end,
	},
	swapCar = {
		run = function(player, argument)
			return VehicleTools.swap(player, field(argument, "vehicle"))
		end,
	},
	despawnCar = {
		run = function(player)
			return VehicleTools.despawn(player)
		end,
	},
	repairCar = {
		run = function(player)
			return VehicleTools.repair(player)
		end,
	},
	unflipCar = {
		run = function(player, argument)
			return VehicleTools.unflip(player, field(argument, "toRecovery") == true)
		end,
	},
	resetBuild = {
		run = function(player)
			return VehicleTools.resetBuild(player)
		end,
	},
	readTuning = {
		isQuiet = true,
		run = function(player)
			return { ok = true, value = VehicleTools.readTuning(player) }
		end,
	},
	tune = {
		run = function(player, argument)
			return VehicleTools.tune(player, field(argument, "key"), field(argument, "value"))
		end,
	},
	resetTuning = {
		run = function(player)
			return VehicleTools.resetTuning(player)
		end,
	},

	doors = {
		isQuiet = true,
		run = function()
			return { ok = true, value = EnvironmentTools.listDoors() }
		end,
	},
	setDoor = {
		run = function(_, argument)
			return EnvironmentTools.setDoor(field(argument, "door"), field(argument, "state"))
		end,
	},
	setTime = {
		run = function(_, argument)
			return EnvironmentTools.setTime(field(argument, "time"))
		end,
	},
	setLighting = {
		run = function(_, argument)
			return EnvironmentTools.setLighting(field(argument, "preset"))
		end,
	},
	resetEnvironment = {
		run = function()
			return EnvironmentTools.reset()
		end,
	},

	queueMinimum = {
		isQuiet = true,
		run = function()
			return { ok = true, value = MatchmakingService.getMinimum() }
		end,
	},
	-- { minimum }: how many queued players a Showdown needs, on this server until it restarts.
	setQueueMinimum = {
		run = function(_, argument)
			return MatchmakingService.setMinimum(field(argument, "minimum"))
		end,
	},

	serverStats = {
		isQuiet = true,
		run = function(player)
			return { ok = true, value = ServerStats.read(player) }
		end,
	},

	tests = {
		feature = "Tests",
		isQuiet = true,
		run = function()
			return { ok = true, value = DevTests.list() }
		end,
	},
	runTest = {
		feature = "Tests",
		run = function(player, argument)
			return DevTests.run(player, field(argument, "test"))
		end,
	},

	reports = {
		isQuiet = true,
		run = function(_, argument)
			local function choice(name: string, choices: { ReportRules.Choice }): string?
				local value = field(argument, name)
				return if ReportRules.isChoice(choices, value) then value :: string else nil
			end
			return FeedbackService.list({
				category = choice("category", ReportRules.CATEGORIES),
				severity = choice("severity", ReportRules.SEVERITIES),
				status = choice("status", ReportRules.STATUSES),
				search = ReportRules.cleanText(field(argument, "search"), 60),
			})
		end,
	},
	report = {
		isQuiet = true,
		run = function(_, argument)
			return FeedbackService.get(field(argument, "id"))
		end,
	},
	setReportStatus = {
		run = function(_, argument)
			return FeedbackService.setStatus(field(argument, "id"), field(argument, "status"))
		end,
	},
}

if not DrivingConfig.enabled then
	for _, key in { "repairCar", "unflipCar", "readTuning", "tune", "resetTuning" } do
		commands[key] = nil
	end
end

local DevCommands = {}

function DevCommands.run(player: Player, name: unknown, argument: unknown): Result
	-- First, and on every call. Nothing below runs for anyone else, and the answer says nothing
	-- about which commands exist.
	if not DevPermissions.isDeveloper(player) or player.Parent ~= Players then
		return { ok = false, error = "NotAllowed" }
	end
	if
		player:GetAttribute("MatchId")
		and (
			name == "spawnCar"
			or name == "swapCar"
			or name == "resetBuild"
			or name == "despawnCar"
			or name == "teleport"
			or name == "runTest"
		)
	then
		return { ok = false, error = "InMatch" }
	end
	local command = if type(name) == "string" then commands[name] else nil
	if not command then
		return { ok = false, error = "UnknownCommand" }
	end
	if command.feature and not DevPermissions.isOn(command.feature) then
		return { ok = false, error = "Disabled" }
	end
	if not command.isQuiet then
		print(`[DevTools] {player.Name} used {name}`)
	end
	return command.run(player, argument)
end

return DevCommands
