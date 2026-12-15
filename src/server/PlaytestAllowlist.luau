--[[
	Who may join a private playtest. This is a second lock: Roblox's own permissions on a private
	experience are the first, and are enough for most tests. See docs/PLAYTEST_GUIDE.md.

	When enabled, everyone who is not listed is removed as they join. The owner of the experience and
	everyone in Studio are always let in.
]]

local PlaytestRules = require("./PlaytestRules")

local allowlist: PlaytestRules.Allowlist = {
	enabled = false,

	-- The number in a player's profile address: roblox.com/users/<UserId>/profile
	userIds = {},

	-- Members of this group with at least this rank, from 1 to 255. Group 0 means no group.
	groupId = 0,
	minRank = 1,
}

return allowlist
