--[[
	Who may use the developer toolkit. This file stays on the server, so players cannot read it.

	Add a developer by the number in their profile address: roblox.com/users/<UserId>/profile
	To turn the toolkit off for everyone, use EnableDevToolkit in DevToolsConfig.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevToolsRules = require(ReplicatedStorage.Shared.DevTools.DevToolsRules)

local developers: DevToolsRules.DeveloperList = {
	userIds = {},
	-- The account that owns the experience. Does nothing when a group owns it.
	includesOwner = true,
	-- Everyone testing in Studio, where they can already change the game.
	includesStudio = true,
}

return developers
