--[[
	Client entry point. Confirms the server speaks the same protocol, then starts
	controllers.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local CustomizationController = require("./Controllers/CustomizationController")
local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local LobbyController = require("./Controllers/LobbyController")
local RemoteClient = require("./Network/RemoteClient")
local VehicleController = require("./Controllers/VehicleController")

local result = RemoteClient.invoke("GetSessionInfo")
if not result.ok then
	error(`[Client] Could not reach the server: {result.error}`)
end

if result.value.protocolVersion ~= Constants.PROTOCOL_VERSION then
	error(
		`[Client] Protocol mismatch: client {Constants.PROTOCOL_VERSION}, server {result.value.protocolVersion}`
	)
end

VehicleController.start()
CustomizationController.start()
if DrivingConfig.enabled then
	require("./Controllers/DrivingController").start()
end
-- Waits for the showroom to stream in, so it runs on its own thread.
task.spawn(LobbyController.start)

-- Last and on its own thread, so a problem in these tools cannot stop the game.
task.spawn(function()
	require("./DevTools/ToolkitController").start()
end)

print(`[Client] Connected to Automotive Showdown {result.value.gameVersion}`)
