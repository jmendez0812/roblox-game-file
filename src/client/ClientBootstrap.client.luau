--[[
	Client entry point. Confirms the server speaks the same protocol, then starts
	controllers.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local RemoteClient = require("./Network/RemoteClient")

local result = RemoteClient.invoke("GetSessionInfo")
if not result.ok then
	error(`[Client] Could not reach the server: {result.error}`)
end

if result.value.protocolVersion ~= Constants.PROTOCOL_VERSION then
	error(
		`[Client] Protocol mismatch: client {Constants.PROTOCOL_VERSION}, server {result.value.protocolVersion}`
	)
end

print(`[Client] Connected to Automotive Showdown {result.value.gameVersion}`)
