--[[
	What happens to a full Showdown roster once it leaves the queue.

	The match engine does not exist yet (Phase 3, which waits on ADR-007). Until it does, this marks
	the players as matched under one match id, so every client can show "match found", and then
	returns them to the lobby. It does not pretend a match is played: nothing is scored or awarded.

	When Phase 3 lands, `start` is the one place to change:
	- one place:  give the roster to MatchService.
	- several places (ADR-007): reserve a server with TeleportService:ReserveServer and send the
	  whole roster in one TeleportService:TeleportAsync call, so parties stay together.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local MatchHandoff = {}

function MatchHandoff.start(players: { Player })
	local matchId = HttpService:GenerateGUID(false)
	print(`[MatchHandoff] Match {matchId} found for {#players} players`)

	for _, player in players do
		player:SetAttribute(Constants.QUEUE_STATUS_ATTRIBUTE, "MatchFound")
		player:SetAttribute(Constants.QUEUED_AT_ATTRIBUTE, nil)
		player:SetAttribute(Constants.MATCH_ID_ATTRIBUTE, matchId)
	end

	task.delay(GameConfig.matchmaking.matchFoundSeconds, function()
		for _, player in players do
			if
				player.Parent == Players
				and player:GetAttribute(Constants.MATCH_ID_ATTRIBUTE) == matchId
			then
				player:SetAttribute(Constants.QUEUE_STATUS_ATTRIBUTE, nil)
				player:SetAttribute(Constants.MATCH_ID_ATTRIBUTE, nil)
			end
		end
	end)
end

return MatchHandoff
