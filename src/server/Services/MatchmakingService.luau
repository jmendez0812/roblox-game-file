--[[
	The one Showdown queue. Quick Play in the menu and the arena terminal in the showroom both call
	`JoinQueue`; only the source differs, and the terminal is checked for reach on the server.

	The queue rules are in QueueRules. This service adds Roblox: players, parties, time, remotes
	and replication. Every client sees the queue through attributes, not remotes:
	- ReplicatedStorage.MatchmakingState: Phase, Queued, MinPlayers, TargetPlayers, MaxPlayers and
	  StartsAt (server time, only while a countdown runs).
	- Each Player: QueueStatus ("Queued" or "MatchFound"), QueuedAt and MatchId.

	A full match goes to MatchHandoff. This server is the only matchmaker: when matches move to
	their own servers (ADR-007), the queue can move to MemoryStoreService behind the same remotes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.GameConfig)
local QueueRules = require(Shared.Matchmaking.QueueRules)
local Types = require(Shared.Types)
local MatchHandoff = require("./MatchHandoff")
local RemoteRegistry = require("../Network/RemoteRegistry")

local UPDATE_SECONDS = 0.25
-- The part of each arena terminal that players must stand near.
local TERMINAL_TAG = "ShowdownTerminal"

-- A copy, because a developer can change the minimum on a running server (setMinimum).
local settings = table.clone(GameConfig.matchmaking)
if game:GetService("RunService"):IsStudio() then
	settings.minPlayers = 2
	settings.targetPlayers = 2
end
local queue = QueueRules.new()
local state: Folder

local MatchmakingService = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function publish()
	state:SetAttribute("Phase", if MatchHandoff.busy() then "Busy" else QueueRules.phase(queue))
	state:SetAttribute("Queued", #queue.entries)
	state:SetAttribute("StartsAt", queue.startsAt)
end

local function setStatus(player: Player, status: string?, queuedAt: number?)
	player:SetAttribute(Constants.QUEUE_STATUS_ATTRIBUTE, status)
	player:SetAttribute(Constants.QUEUED_AT_ATTRIBUTE, queuedAt)
end

-- Players who came in the same Roblox party share a group, so a match takes all or none of them.
local function groupOf(player: Player): string
	return if player.PartyId ~= "" then `party:{player.PartyId}` else `solo:{player.UserId}`
end

-- Whether the player stands within reach of one of the arena terminals.
local function isNearTerminal(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local showroom = Workspace:FindFirstChild(Constants.SHOWROOM_NAME)
	if not showroom then
		return false
	end
	for _, item in showroom:GetDescendants() do
		if item:IsA("BasePart") and item:HasTag(TERMINAL_TAG) then
			if (item.Position - root.Position).Magnitude <= settings.terminalReach then
				return true
			end
		end
	end
	return false
end

function MatchmakingService.join(player: Player, source: unknown): Types.RemoteResult<boolean>
	if source ~= "QuickPlay" and source ~= "Terminal" then
		return { ok = false, error = "InvalidSource" }
	end
	if player.Parent ~= Players then
		return { ok = false, error = "PlayerLeft" }
	end
	if player:GetAttribute(Constants.QUEUE_STATUS_ATTRIBUTE) == "MatchFound" then
		return { ok = false, error = "MatchFound" }
	end
	if source == "Terminal" and not isNearTerminal(player) then
		return { ok = false, error = "TooFar" }
	end

	local joinedAt = now()
	local isJoined, problem = QueueRules.join(queue, player.UserId, groupOf(player), joinedAt)
	if not isJoined then
		return { ok = false, error = problem or "AlreadyQueued" }
	end
	setStatus(player, "Queued", joinedAt)
	publish()
	return { ok = true, value = true }
end

local function startMatch(roster: { QueueRules.Entry })
	local players: { Player } = {}
	for _, entry in roster do
		local player = Players:GetPlayerByUserId(entry.userId)
		if player then
			table.insert(players, player)
		end
	end
	MatchHandoff.start(players)
end

local function update()
	-- Someone may have left without the PlayerRemoving event reaching the queue first.
	for _, entry in table.clone(queue.entries) do
		if not Players:GetPlayerByUserId(entry.userId) then
			QueueRules.leave(queue, entry.userId)
		end
	end
	if MatchHandoff.busy() then
		queue.startsAt = nil
		publish()
		return
	end
	local roster = QueueRules.update(queue, settings, now())
	if roster then
		startMatch(roster)
	end
	publish()
end

function MatchmakingService.leave(player: Player): Types.RemoteResult<boolean>
	if not QueueRules.leave(queue, player.UserId) then
		return { ok = false, error = "NotQueued" }
	end
	setStatus(player, nil, nil)
	-- Stops a countdown at once if this left too few, rather than on the next update.
	update()
	return { ok = true, value = true }
end

-- Whether the player is in the queue, for other services.
function MatchmakingService.isQueued(player: Player): boolean
	return QueueRules.contains(queue, player.UserId)
end

-- The queue's minimum on this server, and the one GameConfig ships with.
function MatchmakingService.getMinimum(): { current: number, default: number, max: number }
	return {
		current = settings.minPlayers,
		default = GameConfig.matchmaking.minPlayers,
		max = settings.maxPlayers,
	}
end

-- Changes how many queued players a match needs, on this server only, until it restarts. Only
-- developer commands call this; DevCommands checks the caller first.
function MatchmakingService.setMinimum(value: unknown): Types.RemoteResult<number>
	if not QueueRules.isMinimum(value, settings.maxPlayers) then
		return { ok = false, error = "InvalidMinimum" }
	end
	settings.minPlayers = value :: number
	state:SetAttribute("MinPlayers", settings.minPlayers)
	-- Starts or stops a countdown at once for the players already waiting.
	update()
	return { ok = true, value = settings.minPlayers }
end

function MatchmakingService.start()
	state = Instance.new("Folder")
	state.Name = Constants.MATCHMAKING_STATE_NAME
	state:SetAttribute("MinPlayers", settings.minPlayers)
	state:SetAttribute("TargetPlayers", settings.targetPlayers)
	state:SetAttribute("MaxPlayers", settings.maxPlayers)
	publish()
	state.Parent = ReplicatedStorage

	MatchHandoff.bind()
	RemoteRegistry.bind("JoinQueue", MatchmakingService.join)
	RemoteRegistry.bind("LeaveQueue", MatchmakingService.leave)

	Players.PlayerRemoving:Connect(function(player)
		if QueueRules.leave(queue, player.UserId) then
			update()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(UPDATE_SECONDS)
			local succeeded, problem: any = pcall(update)
			if not succeeded then
				warn(`[MatchmakingService] Update failed: {problem}`)
			end
		end
	end)
end

return MatchmakingService
