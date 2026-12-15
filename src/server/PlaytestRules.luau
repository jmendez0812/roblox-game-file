--[[
	Decides who the playtest allowlist lets in. PlaytestGuard acts on the answer.
]]

export type Allowlist = {
	enabled: boolean,
	userIds: { number },
	groupId: number,
	minRank: number,
}

local MAX_RANK = 255

local PlaytestRules = {}

local function isWhole(value: unknown, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

-- Returns readable problems; an empty list means the allowlist can be used.
function PlaytestRules.validate(allowlist: Allowlist): { string }
	local problems: { string } = {}
	for index, userId in allowlist.userIds do
		if not isWhole(userId, 1, math.huge) then
			table.insert(problems, `userIds[{index}] must be a UserId, not a name`)
		end
	end
	if not isWhole(allowlist.groupId, 0, math.huge) then
		table.insert(problems, "groupId must be a group's id, or 0 for none")
	end
	-- Rank 0 is everyone who is not in the group.
	if not isWhole(allowlist.minRank, 1, MAX_RANK) then
		table.insert(problems, `minRank must be from 1 to {MAX_RANK}`)
	end
	return problems
end

-- `getRank` is called only when a group decides it. It returns nil if Roblox did not answer.
function PlaytestRules.isAllowed(
	allowlist: Allowlist,
	userId: number,
	ownerId: number?,
	getRank: (groupId: number) -> number?
): boolean
	if not allowlist.enabled or userId == ownerId then
		return true
	end
	if table.find(allowlist.userIds, userId) then
		return true
	end
	if allowlist.groupId == 0 then
		return false
	end
	local rank = getRank(allowlist.groupId)
	return rank ~= nil and rank >= allowlist.minRank
end

return PlaytestRules
