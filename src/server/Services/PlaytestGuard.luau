--[[
	Removes players the playtest allowlist does not let in. It does nothing while the list is off.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PlaytestAllowlist = require("../PlaytestAllowlist")
local PlaytestRules = require("../PlaytestRules")

local KICK_MESSAGE = "This is a private playtest. Ask the owner to add you to the tester list."
local RANK_ATTEMPTS = 3
local RETRY_SECONDS = 1

local PlaytestGuard = {}

-- The highest rank the player has in the group: 0 for someone who is not in it.
local function getRank(player: Player, groupId: number): number?
	for attempt = 1, RANK_ATTEMPTS do
		local succeeded, result = pcall(function()
			return GroupService:GetRolesInGroupAsync(player.UserId, groupId)
		end)
		if succeeded then
			-- Plain members can have no roles listed, and they count as rank 1.
			local rank = if result.IsMember then 1 else 0
			for _, role in result.Roles do
				rank = math.max(rank, role.Rank)
			end
			return rank
		end
		if attempt < RANK_ATTEMPTS then
			task.wait(RETRY_SECONDS)
		end
	end
	warn(`[PlaytestGuard] Could not read {player.Name}'s rank in group {groupId}`)
	return nil
end

local function check(player: Player)
	local ownerId = if game.CreatorType == Enum.CreatorType.User then game.CreatorId else nil
	local isAllowed = PlaytestRules.isAllowed(
		PlaytestAllowlist,
		player.UserId,
		ownerId,
		function(groupId)
			return getRank(player, groupId)
		end
	)
	if not isAllowed then
		print(`[PlaytestGuard] {player.Name} ({player.UserId}) is not on the tester list`)
		player:Kick(KICK_MESSAGE)
	end
end

function PlaytestGuard.start()
	local problems = PlaytestRules.validate(PlaytestAllowlist)
	if #problems > 0 then
		error(`[PlaytestGuard] Invalid allowlist:\n- {table.concat(problems, "\n- ")}`)
	end
	if not PlaytestAllowlist.enabled or RunService:IsStudio() then
		return
	end
	Players.PlayerAdded:Connect(check)
	for _, player in Players:GetPlayers() do
		task.spawn(check, player)
	end
end

return PlaytestGuard
