--[[
	Values that are part of the code contract rather than game tuning.
	Anything a designer might adjust belongs in Config instead.
]]

return table.freeze({
	GAME_VERSION = "0.7.0",

	-- Increase when a remote's name, arguments or result shape changes. The client
	-- compares this against the server to detect mismatched code.
	PROTOCOL_VERSION = 11,

	REMOTES_FOLDER_NAME = "Remotes",

	-- Workspace folder holding every spawned vehicle.
	VEHICLES_FOLDER_NAME = "Vehicles",

	-- Attribute on a vehicle holding the UserId of whoever is driving it, or nil.
	DRIVER_ATTRIBUTE = "DriverUserId",

	-- ReplicatedStorage folder whose attributes describe the Showdown queue for every client:
	-- Phase, Queued, MinPlayers, TargetPlayers, MaxPlayers and StartsAt (server time, while filling).
	MATCHMAKING_STATE_NAME = "MatchmakingState",

	-- Player attribute: "Queued" or "MatchFound" while the player is in matchmaking, otherwise nil.
	QUEUE_STATUS_ATTRIBUTE = "QueueStatus",
	-- Player attribute: server time when the player joined the queue.
	QUEUED_AT_ATTRIBUTE = "QueuedAt",
	-- Player attribute: the match the player was placed in.
	MATCH_ID_ATTRIBUTE = "MatchId",

	-- Workspace model of the lobby showroom.
	SHOWROOM_NAME = "Showroom",

	-- True on a vehicle standing in its bay, from when it is brought out until it is driven.
	IN_BAY_ATTRIBUTE = "IsInBay",
})
