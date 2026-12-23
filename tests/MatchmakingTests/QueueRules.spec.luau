local GameConfig = require("../../src/shared/Config/GameConfig")
local QueueRules = require("../../src/shared/Matchmaking/QueueRules")
local TestKit = require("../TestKit")

local SETTINGS: QueueRules.Settings = {
	minPlayers = 6,
	targetPlayers = 10,
	maxPlayers = 12,
	fillSeconds = 30,
	targetReachedSeconds = 8,
}

-- A queue holding `count` solo players who joined one second apart, from time 0.
local function queueOf(count: number): QueueRules.Queue
	local queue = QueueRules.new()
	for userId = 1, count do
		QueueRules.join(queue, userId, `solo{userId}`, userId - 1)
	end
	return queue
end

local function ids(entries: { QueueRules.Entry }): string
	local list = {}
	for _, entry in entries do
		table.insert(list, tostring(entry.userId))
	end
	return table.concat(list, ",")
end

return {
	{
		name = "the shipped settings are the ones these tests use",
		run = function()
			for name, value in SETTINGS do
				TestKit.equal((GameConfig.matchmaking :: any)[name], value, name)
			end
		end,
	},
	{
		name = "a player cannot queue twice",
		run = function()
			local queue = QueueRules.new()
			TestKit.isTrue((QueueRules.join(queue, 1, "a", 0)), "first join")
			local isJoined, problem = QueueRules.join(queue, 1, "a", 1)
			TestKit.isTrue(not isJoined, "second join refused")
			TestKit.equal(problem, "AlreadyQueued")
			TestKit.equal(#queue.entries, 1, "entries")
		end,
	},
	{
		name = "nothing starts below the minimum, however long players wait",
		run = function()
			local queue = queueOf(5)
			TestKit.equal(QueueRules.update(queue, SETTINGS, 10_000), nil)
			TestKit.equal(QueueRules.phase(queue), "Searching")
			TestKit.equal(queue.startsAt, nil, "countdown")
		end,
	},
	{
		name = "the minimum starts the fill countdown, and the match starts when it ends",
		run = function()
			local queue = queueOf(6)
			TestKit.equal(QueueRules.update(queue, SETTINGS, 100), nil)
			TestKit.equal(QueueRules.phase(queue), "Filling")
			TestKit.equal(queue.startsAt, 130, "countdown end")
			TestKit.equal(QueueRules.update(queue, SETTINGS, 129.9), nil)
			local roster = QueueRules.update(queue, SETTINGS, 130)
			TestKit.equal(roster and ids(roster), "1,2,3,4,5,6")
			TestKit.equal(QueueRules.phase(queue), "Empty")
		end,
	},
	{
		name = "reaching the target shortens the countdown but never lengthens it",
		run = function()
			local queue = queueOf(6)
			QueueRules.update(queue, SETTINGS, 100)
			for userId = 7, 10 do
				QueueRules.join(queue, userId, `solo{userId}`, 101)
			end
			QueueRules.update(queue, SETTINGS, 101)
			TestKit.equal(queue.startsAt, 109, "short countdown")
			QueueRules.update(queue, SETTINGS, 105)
			TestKit.equal(queue.startsAt, 109, "unchanged later")
		end,
	},
	{
		name = "dropping below the minimum stops the countdown",
		run = function()
			local queue = queueOf(6)
			QueueRules.update(queue, SETTINGS, 100)
			TestKit.isTrue(QueueRules.leave(queue, 3), "left")
			TestKit.isTrue(not QueueRules.leave(queue, 3), "second leave does nothing")
			TestKit.equal(QueueRules.update(queue, SETTINGS, 200), nil)
			TestKit.equal(QueueRules.phase(queue), "Searching")
		end,
	},
	{
		name = "a match takes at most the maximum, the longest waiting first",
		run = function()
			local queue = queueOf(14)
			local roster = QueueRules.update(queue, SETTINGS, 100)
			TestKit.equal(roster, nil, "countdown first")
			roster = QueueRules.update(queue, SETTINGS, 108)
			TestKit.equal(roster and #roster, 12, "roster size")
			TestKit.equal(ids(queue.entries), "13,14", "left for the next match")
		end,
	},
	{
		name = "a party plays together, or waits for the next match together",
		run = function()
			local queue = queueOf(10)
			-- A party of three joins last; only two places remain.
			for userId = 11, 13 do
				QueueRules.join(queue, userId, "party", 20)
			end
			QueueRules.join(queue, 14, "solo14", 21)
			QueueRules.update(queue, SETTINGS, 30)
			local roster = QueueRules.update(queue, SETTINGS, 40)
			TestKit.equal(roster and ids(roster), "1,2,3,4,5,6,7,8,9,10,14")
			TestKit.equal(ids(queue.entries), "11,12,13", "party kept together")
		end,
	},
	{
		name = "a party bigger than a match is split rather than stuck forever",
		run = function()
			local queue = QueueRules.new()
			for userId = 1, 13 do
				QueueRules.join(queue, userId, "huge", 0)
			end
			QueueRules.update(queue, SETTINGS, 0)
			local roster = QueueRules.update(queue, SETTINGS, 10)
			TestKit.equal(roster and #roster, 12)
		end,
	},
	{
		name = "incompatible parties do not leave a countdown stuck at zero",
		run = function()
			local queue = QueueRules.new()
			for id = 1, 13 do
				QueueRules.join(queue, id, if id <= 5 then "first" else "second", 0)
			end
			QueueRules.update(queue, SETTINGS, 0)
			TestKit.equal(QueueRules.update(queue, SETTINGS, 8), nil)
			TestKit.equal(queue.startsAt, nil)
			TestKit.equal(#queue.entries, 13)
		end,
	},
	{
		name = "parties that leave too few places keep the queue waiting",
		run = function()
			local queue = QueueRules.new()
			for userId = 1, 7 do
				QueueRules.join(queue, userId, "a", 0)
			end
			for userId = 8, 13 do
				QueueRules.join(queue, userId, "b", 1)
			end
			-- Group b (6) does not fit after group a (7), and 7 >= 6, so a plays alone.
			QueueRules.update(queue, SETTINGS, 1)
			local roster = QueueRules.update(queue, SETTINGS, 20)
			TestKit.equal(roster and #roster, 7)
			TestKit.equal(#queue.entries, 6, "group b waits")
		end,
	},
	{
		name = "a minimum is a whole number of players from 1 to the maximum",
		run = function()
			for _, good in { 1, 2, 6, 12 } do
				TestKit.equal(QueueRules.isMinimum(good, 12), true, tostring(good))
			end
			for _, bad in { 0, -1, 13, 2.5, 0 / 0, math.huge, "3", true, {} } :: { any } do
				TestKit.equal(QueueRules.isMinimum(bad, 12), false, tostring(bad))
			end
			TestKit.equal(QueueRules.isMinimum(nil, 12), false, "nil")
		end,
	},
	{
		name = "with a minimum of 1, one player starts a match after the countdown",
		run = function()
			local settings = table.clone(SETTINGS)
			settings.minPlayers = 1
			local queue = queueOf(1)
			TestKit.equal(QueueRules.update(queue, settings, 0), nil, "the countdown starts")
			TestKit.equal(QueueRules.phase(queue), "Filling")
			local roster = QueueRules.update(queue, settings, SETTINGS.fillSeconds)
			TestKit.equal(roster and ids(roster), "1")
			TestKit.equal(#queue.entries, 0)
		end,
	},
	{
		name = "a minimum above the target still waits for the minimum",
		run = function()
			local settings = table.clone(SETTINGS)
			settings.minPlayers = 12
			local queue = queueOf(11)
			TestKit.equal(QueueRules.update(queue, settings, 100), nil)
			TestKit.equal(QueueRules.phase(queue), "Searching")
			QueueRules.join(queue, 12, "solo12", 100)
			QueueRules.update(queue, settings, 100)
			local roster = QueueRules.update(queue, settings, 100 + SETTINGS.targetReachedSeconds)
			TestKit.equal(roster and #roster, 12)
		end,
	},
} :: TestKit.Spec
