--[[
	Creates the remotes in RemoteDefinitions and routes calls to server handlers.

	Usage: call `bind` once per remote, then `publish` once. Clients cannot see any
	remote until `publish`, so they can never reach one without a handler.

	Handlers receive untrusted arguments typed `unknown` and must validate them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local RemoteDefinitions = require(ReplicatedStorage.Shared.Network.RemoteDefinitions)
local Types = require(ReplicatedStorage.Shared.Types)
local RateLimiter = require("./RateLimiter")

export type Handler = (player: Player, ...unknown) -> Types.RemoteResult<any>

local handlers: { [string]: Handler } = {}
local published = false

local RemoteRegistry = {}

function RemoteRegistry.bind(name: string, handler: Handler)
	assert(not published, `Cannot bind remote "{name}" after publish`)
	assert(RemoteDefinitions[name], `Remote "{name}" is not in RemoteDefinitions`)
	assert(not handlers[name], `Remote "{name}" already has a handler`)
	handlers[name] = handler
end

-- Gives each of these remotes a handler that refuses, unless it already has one. For optional
-- features, whose remotes must still exist when the feature is off or could not start.
function RemoteRegistry.refuseUnbound(names: { string })
	for _, name in names do
		if not handlers[name] then
			RemoteRegistry.bind(name, function()
				return { ok = false, error = "Disabled" }
			end)
		end
	end
end

function RemoteRegistry.publish()
	assert(not published, "RemoteRegistry.publish was called twice")

	local folder = Instance.new("Folder")
	folder.Name = Constants.REMOTES_FOLDER_NAME

	local limiters: { RateLimiter.RateLimiter } = {}

	for name, definition in RemoteDefinitions do
		local handler = handlers[name]
		assert(handler, `Remote "{name}" has no handler`)

		local limiter = RateLimiter.new(definition.burst, definition.perSecond)
		table.insert(limiters, limiter)

		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.OnServerInvoke = function(player: Player, ...: unknown): Types.RemoteResult<any>
			if not limiter.tryConsume(player) then
				return { ok = false, error = "RateLimited" }
			end

			local succeeded, result = pcall(handler, player, ...)
			if not succeeded then
				warn(`[RemoteRegistry] {name} failed for {player.Name}: {result}`)
				return { ok = false, error = "InternalError" }
			end
			return result
		end
		remote.Parent = folder
	end

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter.forget(player)
		end
	end)

	published = true
	folder.Parent = ReplicatedStorage
end

return RemoteRegistry
