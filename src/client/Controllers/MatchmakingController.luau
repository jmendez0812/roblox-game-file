--[[
	The client's view of the Showdown queue, and the only code that asks to join or leave it.

	Quick Play and the arena terminal both call `join`, so they share one request path and one
	server queue. The state comes from attributes the server sets; this controller never decides
	anything itself. Only one request is in flight at a time, so double presses cannot queue twice.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Types = require(ReplicatedStorage.Shared.Types)
local RemoteClient = require("../Network/RemoteClient")

local STATE_TIMEOUT = 30

export type Status = "Idle" | "Queued" | "MatchFound"

export type View = {
	status: Status,
	-- Empty, Searching or Filling: the queue as a whole.
	phase: string,
	queued: number,
	minPlayers: number,
	targetPlayers: number,
	maxPlayers: number,
	-- Server time when the countdown ends, while one runs.
	startsAt: number?,
	-- Server time when this player joined.
	queuedAt: number?,
	isBusy: boolean,
	-- A readable refusal from the last request, if it failed.
	problem: string?,
}

local MESSAGES: { [string]: string } = {
	AlreadyQueued = "You are already in the queue.",
	MatchFound = "Your match is being set up.",
	TooFar = "Walk up to the terminal to queue from it.",
	NotQueued = "You are not in the queue.",
	RateLimited = "Slow down a little, then try again.",
	NetworkError = "Connection problem. Please try again.",
	RemoteUnavailable = "Matchmaking is not available right now.",
	InternalError = "Matchmaking had a problem. Please try again.",
}

local state: Instance? = nil
local isBusy = false
local problem: string? = nil
local listeners: { (View) -> () } = {}

local MatchmakingController = {}

function MatchmakingController.getView(): View
	local player = Players.LocalPlayer
	local function read(name: string, default: any): any
		local value = if state then state:GetAttribute(name) else nil
		return if value == nil then default else value
	end
	local status = player:GetAttribute(Constants.QUEUE_STATUS_ATTRIBUTE)
	return {
		status = if status == "Queued" or status == "MatchFound" then status else "Idle",
		phase = read("Phase", "Empty"),
		queued = read("Queued", 0),
		minPlayers = read("MinPlayers", 0),
		targetPlayers = read("TargetPlayers", 0),
		maxPlayers = read("MaxPlayers", 0),
		startsAt = read("StartsAt", nil),
		queuedAt = player:GetAttribute(Constants.QUEUED_AT_ATTRIBUTE) :: number?,
		isBusy = isBusy,
		problem = problem,
	}
end

local function notify()
	local view = MatchmakingController.getView()
	for _, listener in table.clone(listeners) do
		task.spawn(listener, view)
	end
end

-- Calls `listener` with the current view now and after every change. Returns a disconnect.
function MatchmakingController.observe(listener: (View) -> ()): () -> ()
	table.insert(listeners, listener)
	task.spawn(listener, MatchmakingController.getView())
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

local function request(name: string, ...: any): boolean
	if isBusy then
		return false
	end
	isBusy = true
	problem = nil
	notify()
	local result: Types.RemoteResult<any> = RemoteClient.invoke(name, ...)
	isBusy = false
	if not result.ok then
		problem = MESSAGES[result.error] or "Something went wrong. Please try again."
	end
	notify()
	return result.ok
end

-- Joins the queue. Yields. Both entry points call this with their own source.
function MatchmakingController.join(source: Types.QueueSource): boolean
	return request("JoinQueue", source)
end

-- Leaves the queue. Yields.
function MatchmakingController.leave(): boolean
	return request("LeaveQueue")
end

function MatchmakingController.clearProblem()
	if problem then
		problem = nil
		notify()
	end
end

function MatchmakingController.start()
	local player = Players.LocalPlayer
	for _, name in
		{
			Constants.QUEUE_STATUS_ATTRIBUTE,
			Constants.QUEUED_AT_ATTRIBUTE,
			Constants.MATCH_ID_ATTRIBUTE,
		}
	do
		player:GetAttributeChangedSignal(name):Connect(notify)
	end
	task.spawn(function()
		state = ReplicatedStorage:WaitForChild(Constants.MATCHMAKING_STATE_NAME, STATE_TIMEOUT)
		if state then
			state.AttributeChanged:Connect(notify)
		end
		notify()
	end)
end

return MatchmakingController
