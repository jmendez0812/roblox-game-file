--[[
	The only place client code talks to the server.

	`invoke` yields, never throws, and always returns a RemoteResult, so callers handle
	network failure and server rejection the same way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Types = require(ReplicatedStorage.Shared.Types)

local REMOTE_TIMEOUT_SECONDS = 15

local RemoteClient = {}

function RemoteClient.invoke(name: string, ...: any): Types.RemoteResult<any>
	local folder =
		ReplicatedStorage:WaitForChild(Constants.REMOTES_FOLDER_NAME, REMOTE_TIMEOUT_SECONDS)
	local remote = folder and folder:WaitForChild(name, REMOTE_TIMEOUT_SECONDS)
	if not remote or not remote:IsA("RemoteFunction") then
		return { ok = false, error = "RemoteUnavailable" }
	end

	local succeeded, result = pcall(remote.InvokeServer, remote, ...)
	if not succeeded then
		warn(`[RemoteClient] {name} failed: {result}`)
		return { ok = false, error = "NetworkError" }
	end
	return result
end

return RemoteClient
