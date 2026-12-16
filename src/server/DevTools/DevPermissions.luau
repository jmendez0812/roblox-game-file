--[[
	The only place that decides whether a player may use the developer tools. Every developer command
	asks it each time, so switching the toolkit off or revoking someone works at once.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DevToolsConfig = require(ReplicatedStorage.Shared.Config.DevToolsConfig)
local DevToolsRules = require(ReplicatedStorage.Shared.DevTools.DevToolsRules)
local DevUserIds = require("./DevUserIds")

local revoked: { [number]: boolean } = {}

local DevPermissions = {}

function DevPermissions.isOn(feature: DevToolsRules.Feature): boolean
	return DevToolsRules.isOn(DevToolsConfig, feature)
end

function DevPermissions.isDeveloper(player: Player): boolean
	if revoked[player.UserId] then
		return false
	end
	return DevToolsRules.isDeveloper(
		DevToolsConfig,
		DevUserIds,
		player.UserId,
		if game.CreatorType == Enum.CreatorType.User then game.CreatorId else nil,
		RunService:IsStudio() == true
	)
end

-- Takes a developer's access away, or gives it back, until this server closes. It can never give
-- access to someone who is not on the list. The Studio tests use it to act as a normal player.
function DevPermissions.setRevoked(userId: number, isRevoked: boolean)
	revoked[userId] = isRevoked
end

return DevPermissions
