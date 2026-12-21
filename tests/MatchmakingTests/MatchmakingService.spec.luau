-- Exercise the actual service callbacks at the exact server deadline, without sleeping.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local TestKit = require("../TestKit")
local config = require("../../src/shared/Config/GameConfig")
local shared = {
	Constants = require("../../src/shared/Constants"),
	Config = { GameConfig = config },
	Matchmaking = { QueueRules = require("../../src/shared/Matchmaking/QueueRules") },
	Types = {},
}
local function attribute(self, key, value)
	self[key] = value
end
local function simulate(disconnect: boolean, count: number)
	local time = 0
	local people = {}
	local departing
	local batches = {}
	local players = {
		PlayerRemoving = {
			Connect = function(_, handler)
				departing = handler
			end,
		},
		GetPlayerByUserId = function(_, id)
			return people[id]
		end,
	}
	local services = {
		Players = players,
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		ReplicatedStorage = { Shared = shared },
		Workspace = {
			GetServerTimeNow = function()
				return time
			end,
		},
	}
	local modules = {
		["./MatchHandoff"] = {
			bind = function() end,
			busy = function()
				return false
			end,
			start = function(roster)
				table.insert(batches, roster)
			end,
		},
		["../Network/RemoteRegistry"] = { bind = function() end },
	}
	local service = luau.load(fs.readFile("src/server/Services/MatchmakingService.luau"), {
		environment = {
			game = {
				GetService = function(_, key)
					return services[key]
				end,
			},
			require = function(key)
				return modules[key] or key
			end,
			Instance = {
				new = function()
					return { SetAttribute = attribute }
				end,
			},
			task = { spawn = function() end },
		},
	})()
	service.start()
	for id = 1, count do
		local person = {
			Parent = players,
			UserId = id,
			PartyId = "",
			SetAttribute = attribute,
			GetAttribute = function(self, key)
				return self[key]
			end,
		}
		people[id] = person
		assert(service.join(person, "QuickPlay").ok, "Quick Play join failed")
	end
	local minimum = config.matchmaking.minPlayers
	service.setMinimum(minimum) -- advance without waiting for a heartbeat
	time = config.matchmaking.fillSeconds
	if disconnect then
		departing(people[count])
	else
		assert(service.leave(people[count]).ok, "Cancel failed")
	end
	service.setMinimum(minimum)
	TestKit.equal(#batches, if count > minimum then 1 else 0)
	for id = 1, count - 1 do
		TestKit.equal(service.isQueued(people[id]), count == minimum)
		if count > minimum then
			TestKit.equal(batches[1][id], people[id])
		end
	end
end
return {
	{
		name = "cancel at expiry preserves the handoff",
		run = function()
			simulate(false, 7)
			simulate(false, 6)
		end,
	},
	{
		name = "disconnect at expiry preserves the handoff",
		run = function()
			simulate(true, 7)
			simulate(true, 6)
		end,
	},
}
