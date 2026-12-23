local PlaytestAllowlist = require("../../src/server/PlaytestAllowlist")
local PlaytestConfig = require("../../src/shared/Config/PlaytestConfig")
local PlaytestRules = require("../../src/server/PlaytestRules")
local TestKit = require("../TestKit")
local VehicleAccess = require("../../src/shared/Vehicles/VehicleAccess")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")

local OWNER, FRIEND, STRANGER = 1, 2, 3

local function list(): PlaytestRules.Allowlist
	return { enabled = true, userIds = { FRIEND }, groupId = 0, minRank = 1 }
end

local function noRank(): number?
	error("the group must not be asked")
end

return {
	{
		name = "the allowlist in the game is valid",
		run = function()
			TestKit.equal(table.concat(PlaytestRules.validate(PlaytestAllowlist), "; "), "")
		end,
	},
	{
		name = "lets in the owner and listed players, and nobody else",
		run = function()
			TestKit.equal(PlaytestRules.isAllowed(list(), OWNER, OWNER, noRank), true, "owner")
			TestKit.equal(PlaytestRules.isAllowed(list(), FRIEND, OWNER, noRank), true, "friend")
			TestKit.equal(PlaytestRules.isAllowed(list(), STRANGER, OWNER, noRank), false)
			TestKit.equal(PlaytestRules.isAllowed(list(), STRANGER, nil, noRank), false)
		end,
	},
	{
		name = "lets everyone in while it is off",
		run = function()
			local off = list()
			off.enabled = false
			TestKit.equal(PlaytestRules.isAllowed(off, STRANGER, OWNER, noRank), true)
		end,
	},
	{
		name = "a group rank decides, and no answer from Roblox means no",
		run = function()
			local group = list()
			group.groupId, group.minRank = 99, 10
			local function rank(value: number?): (number) -> number?
				return function()
					return value
				end
			end
			TestKit.equal(PlaytestRules.isAllowed(group, STRANGER, OWNER, rank(10)), true)
			TestKit.equal(PlaytestRules.isAllowed(group, STRANGER, OWNER, rank(9)), false)
			TestKit.equal(PlaytestRules.isAllowed(group, STRANGER, OWNER, rank(nil)), false)
		end,
	},
	{
		name = "reports names used as ids, and a rank everyone has",
		run = function()
			local broken: any = list()
			broken.userIds = { "SomeName" }
			broken.minRank = 0
			local problems = PlaytestRules.validate(broken)
			TestKit.hasMessage(problems, "userIds[1]")
			TestKit.hasMessage(problems, "minRank")
		end,
	},
	{
		name = "playtests unlock every vehicle, and turning that off leaves only Starters",
		run = function()
			local before = PlaytestConfig.unlockAllVehicles
			PlaytestConfig.unlockAllVehicles = true
			local all = VehicleAccess.list()
			PlaytestConfig.unlockAllVehicles = false
			local owned = VehicleAccess.list()
			PlaytestConfig.unlockAllVehicles = before

			TestKit.equal(all[1].id, "tuner_coupe_01", "the starter comes first")
			local total, starters = 0, 0
			for _, car in VehicleConfig do
				if car.unlock.kind == "Starter" then
					starters += 1
				end
				total += 1
			end
			TestKit.equal(#all, total, "every vehicle")
			for _, vehicle in owned do
				TestKit.equal(vehicle.unlock.kind, "Starter", vehicle.id)
			end
			TestKit.equal(#owned, starters, "starters")
		end,
	},
}
