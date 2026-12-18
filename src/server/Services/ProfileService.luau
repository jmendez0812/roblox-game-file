--[[
	A player's progress, as the menu shows it: level, experience, Show Coins and match statistics.

	Player data does not exist yet (Phase 5, see TECHNICAL_ARCHITECTURE.md). Until it does, every
	player starts each session from a new player's values, nothing is saved, and the answer says so
	with `isSaved = false`. These are honest starting values, not test data.

	When DataService arrives, it replaces `newProfile` and `get`; the remote and the menu stay.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local RemoteRegistry = require("../Network/RemoteRegistry")

type SessionProfile = {
	totalExperience: number,
	showCoins: number,
	matchesPlayed: number,
	wins: number,
	podiums: number,
}

local profiles: { [Player]: SessionProfile } = {}

local ProfileService = {}

local function newProfile(): SessionProfile
	return { totalExperience = 0, showCoins = 0, matchesPlayed = 0, wins = 0, podiums = 0 }
end

-- The level reached with `totalExperience`, and the experience into that level.
local function levelFor(totalExperience: number): (number, number)
	local perLevel = GameConfig.progression.experiencePerLevel
	return math.floor(totalExperience / perLevel) + 1, totalExperience % perLevel
end

function ProfileService.get(player: Player): Types.RemoteResult<Types.PlayerProfile>
	local profile = profiles[player]
	if not profile then
		return { ok = false, error = "PlayerLeft" }
	end
	local level, experience = levelFor(profile.totalExperience)
	return {
		ok = true,
		value = {
			level = level,
			experience = experience,
			experienceToNext = GameConfig.progression.experiencePerLevel,
			showCoins = profile.showCoins,
			matchesPlayed = profile.matchesPlayed,
			wins = profile.wins,
			podiums = profile.podiums,
			rank = if profile.matchesPlayed == 0 then "Unranked" else "Rookie",
			isSaved = false,
		},
	}
end

function ProfileService.start()
	local function add(player: Player)
		profiles[player] = newProfile()
	end
	Players.PlayerAdded:Connect(add)
	for _, player in Players:GetPlayers() do
		add(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		profiles[player] = nil
	end)
	RemoteRegistry.bind("GetProfile", ProfileService.get)
end

return ProfileService
