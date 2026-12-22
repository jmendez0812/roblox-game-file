--[[
	Server entry point. Validates configuration, starts services and publishes remotes
	last, so clients never reach a half-started server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ConfigValidator = require(Shared.Config.ConfigValidator)
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.GameConfig)
local DrivingConfig = require(Shared.Config.DrivingConfig)
local HandlingConfig = require(Shared.Config.HandlingConfig)
local PartConfig = require(Shared.Config.PartConfig)
local PlaytestConfig = require(Shared.Config.PlaytestConfig)
local SlotConfig = require(Shared.Config.SlotConfig)
local SuspensionConfig = require(Shared.Config.SuspensionConfig)
local ThemeConfig = require(Shared.Config.ThemeConfig)
local Types = require(Shared.Types)
local VehicleConfig = require(Shared.Config.VehicleConfig)
local DrivingService = require("./Services/DrivingService")
local LobbyService = require("./Services/LobbyService")
local MatchmakingService = require("./Services/MatchmakingService")
local PlaytestGuard = require("./Services/PlaytestGuard")
local ProfileService = require("./Services/ProfileService")
local RemoteRegistry = require("./Network/RemoteRegistry")
local TestTrackService = require("./Services/TestTrackService")
local VehicleService = require("./Services/VehicleService")

local problems = ConfigValidator.validate(
	GameConfig,
	VehicleConfig,
	ThemeConfig,
	PartConfig,
	SlotConfig,
	SuspensionConfig,
	HandlingConfig,
	DrivingConfig,
	PlaytestConfig
)
if #problems > 0 then
	error(`[Server] Invalid configuration:\n- {table.concat(problems, "\n- ")}`)
end

-- Before anything slow, so nobody uninvited gets to play first.
PlaytestGuard.start()

RemoteRegistry.bind(
	"GetSessionInfo",
	function(player: Player): Types.RemoteResult<Types.SessionInfo>
		if game:GetService("RunService"):IsStudio() then
			player:SetAttribute("StudioSessionReady", true)
		end
		return {
			ok = true,
			value = {
				gameVersion = Constants.GAME_VERSION,
				protocolVersion = Constants.PROTOCOL_VERSION,
			},
		}
	end
)

if DrivingConfig.enabled then
	game:GetService("ServerStorage"):WaitForChild("TestTrack").Parent = workspace
	TestTrackService.start()
	DrivingService.start()
else
	RemoteRegistry.refuseUnbound({ "LeaveVehicle", "ResetVehicle" })
	require("./Services/StationaryGarage").start()
end
VehicleService.start()
ProfileService.start()
MatchmakingService.start()
LobbyService.start()

-- The game must start even if the developer tools cannot, so they are also loaded in here. Their
-- remotes refuse every call until something handles them.
local hasToolkit, toolkitProblem = pcall(function()
	require("./DevTools/DevToolkit").start()
end)
if not hasToolkit then
	warn(`[Server] The developer toolkit and feedback are off: {toolkitProblem}`)
end
RemoteRegistry.refuseUnbound({ "GetToolkitInfo", "DevCommand", "SubmitReport" })

RemoteRegistry.publish()

print(`[Server] Automotive Showdown {Constants.GAME_VERSION} ready`)
