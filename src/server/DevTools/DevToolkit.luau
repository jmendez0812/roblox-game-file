--[[
	Starts the developer toolkit and playtest feedback on the server. ServerBootstrap calls `start`
	inside a pcall, so a problem here leaves the game running with these remotes refusing every call.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigValidator = require(ReplicatedStorage.Shared.Config.ConfigValidator)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DevToolsConfig = require(ReplicatedStorage.Shared.Config.DevToolsConfig)
local DevToolsRules = require(ReplicatedStorage.Shared.DevTools.DevToolsRules)
local DevCommands = require("./DevCommands")
local DevPermissions = require("./DevPermissions")
local DevUserIds = require("./DevUserIds")
local FeedbackService = require("./FeedbackService")
local RemoteRegistry = require("../Network/RemoteRegistry")
local ServerLog = require("./ServerLog")
local TeleportTools = require("./TeleportTools")

local DevToolkit = {}

function DevToolkit.start()
	local problems = ConfigValidator.validateDevTools(DevToolsConfig)
	for _, problem in DevToolsRules.validateList(DevUserIds) do
		table.insert(problems, `DevUserIds: {problem}`)
	end
	if #problems > 0 then
		error(`invalid configuration: {table.concat(problems, "; ")}`, 0)
	end
	ServerLog.start()
	-- Reports name places too, so this does not depend on the toolkit being on.
	TeleportTools.start()
	FeedbackService.start()

	-- Tells a client what to show. Knowing the answer gives it no access.
	RemoteRegistry.bind("GetToolkitInfo", function(player)
		local isDeveloper = DevPermissions.isDeveloper(player)
		return {
			ok = true,
			value = {
				isDeveloper = isDeveloper,
				hasOverlay = isDeveloper and DevPermissions.isOn("Overlay"),
				hasTests = isDeveloper and DevPermissions.isOn("Tests"),
				hasFeedback = DevPermissions.isOn("Feedback"),
				build = `{Constants.GAME_VERSION} (place {game.PlaceVersion})`,
			},
		}
	end)
	RemoteRegistry.bind("DevCommand", function(player, name, argument)
		return DevCommands.run(player, name, argument)
	end)
	RemoteRegistry.bind("SubmitReport", function(player, report)
		return FeedbackService.submit(player, report)
	end)
end

return DevToolkit
