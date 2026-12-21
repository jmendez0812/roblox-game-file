--[[
	The Showdown queue as plain data, without Roblox services, so its rules are tested in Lune.

	Players queue one by one. A Roblox party shares a `groupId`, and a match takes a whole group or
	none of it, so friends who came together play together. A group bigger than a whole match is
	split, because it could never fit otherwise.

	Rules:
	- Below `minPlayers` nothing starts, however long players wait.
	- Once `minPlayers` are queued, a countdown of `fillSeconds` starts, so more players can join.
	- Once `targetPlayers` are queued, the countdown shortens to `targetReachedSeconds`.
	- When it ends, up to `maxPlayers` leave the queue together as one match, the longest waiting
	  first. Anyone left over keeps their place for the next match.
	- If players leave and the queue drops below the minimum, the countdown stops.

	Times are seconds on one clock, such as `workspace:GetServerTimeNow()`.
]]

export type Settings = {
	minPlayers: number,
	targetPlayers: number,
	maxPlayers: number,
	fillSeconds: number,
	targetReachedSeconds: number,
}

export type Entry = {
	userId: number,
	groupId: string,
	joinedAt: number,
}

export type Queue = {
	entries: { Entry },
	-- When the next match leaves the queue, or nil while too few players are waiting.
	startsAt: number?,
}

-- Empty: nobody waiting. Searching: fewer than the minimum. Filling: a countdown is running.
export type Phase = "Empty" | "Searching" | "Filling"

local QueueRules = {}

function QueueRules.new(): Queue
	return { entries = {}, startsAt = nil }
end

-- Whether `value` can be the queue's minimum: a whole number of players from 1 to `maxPlayers`.
-- Developers lower it on a test server so a few players can start a match.
function QueueRules.isMinimum(value: unknown, maxPlayers: number): boolean
	return type(value) == "number"
		and value == math.floor(value)
		and value >= 1
		and value <= maxPlayers
end

function QueueRules.contains(queue: Queue, userId: number): boolean
	for _, entry in queue.entries do
		if entry.userId == userId then
			return true
		end
	end
	return false
end

-- Adds a player. Refuses with "AlreadyQueued" rather than adding them twice.
function QueueRules.join(
	queue: Queue,
	userId: number,
	groupId: string,
	now: number
): (boolean, string?)
	if QueueRules.contains(queue, userId) then
		return false, "AlreadyQueued"
	end
	table.insert(queue.entries, { userId = userId, groupId = groupId, joinedAt = now })
	return true, nil
end

-- Removes a player. Returns whether they were queued.
function QueueRules.leave(queue: Queue, userId: number): boolean
	for index, entry in queue.entries do
		if entry.userId == userId then
			table.remove(queue.entries, index)
			return true
		end
	end
	return false
end

function QueueRules.phase(queue: Queue): Phase
	if #queue.entries == 0 then
		return "Empty"
	end
	return if queue.startsAt then "Filling" else "Searching"
end

-- Chooses who plays: whole groups in the order their first member joined, up to `maxPlayers`.
function QueueRules.pickRoster(entries: { Entry }, maxPlayers: number): { Entry }
	local groups: { { Entry } } = {}
	local byId: { [string]: { Entry } } = {}
	for _, entry in entries do
		local existing = byId[entry.groupId]
		if existing then
			table.insert(existing, entry)
		else
			local group = { entry }
			byId[entry.groupId] = group
			table.insert(groups, group)
		end
	end

	local roster: { Entry } = {}
	for _, group in groups do
		local room = maxPlayers - #roster
		if room <= 0 then
			break
		end
		if #group <= room then
			table.move(group, 1, #group, #roster + 1, roster)
		elseif #group > maxPlayers then
			-- Too big for any match, so it can only ever play split.
			table.move(group, 1, room, #roster + 1, roster)
		end
	end
	return roster
end

-- Advances the countdown. Returns the players of a match that is ready to start, and takes them
-- out of the queue; otherwise nil.
function QueueRules.update(queue: Queue, settings: Settings, now: number): { Entry }?
	local count = #queue.entries
	if count < settings.minPlayers then
		queue.startsAt = nil
		return nil
	end

	local startsAt = queue.startsAt or now + settings.fillSeconds
	if count >= settings.targetPlayers then
		startsAt = math.min(startsAt, now + settings.targetReachedSeconds)
	end
	queue.startsAt = startsAt
	if now < startsAt then
		return nil
	end

	local roster = QueueRules.pickRoster(queue.entries, settings.maxPlayers)
	if #roster < settings.minPlayers then
		queue.startsAt = nil
		-- Parties that do not fit together left too few. Keep waiting for more players.
		return nil
	end
	for _, entry in roster do
		QueueRules.leave(queue, entry.userId)
	end
	queue.startsAt = nil
	return roster
end

return QueueRules
