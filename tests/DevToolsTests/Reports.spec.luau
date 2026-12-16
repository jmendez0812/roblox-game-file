local DevToolsConfig = require("../../src/shared/Config/DevToolsConfig")
local ReportRules = require("../../src/shared/DevTools/ReportRules")
local ReportStore = require("../../src/shared/DevTools/ReportStore")
local TestKit = require("../TestKit")

local NOW = 1765800000

local function submission(): any
	return {
		category = "Handling",
		severity = "Minor",
		description = "The car got stuck on the lift",
		details = "",
		client = {
			numbers = { fps = 60 },
			words = { device = "Computer" },
			logs = {},
			samples = {},
		},
	}
end

local function problemOf(value: unknown): string
	local result = ReportRules.parse(value)
	return if result.ok then "" else result.error
end

local function makeReport(time: number, letter: string): ReportRules.Report
	return {
		summary = {
			id = `R{os.date("!%y%m%d-%H%M%S", time)}-AAA{letter}`,
			time = time,
			userId = 1,
			userName = "Tester",
			category = "Handling",
			severity = "Minor",
			status = "Open",
			place = "Lobby",
			title = "Stuck",
		},
		description = "Stuck",
		details = "",
		server = {} :: any,
		client = { numbers = {}, words = {}, logs = {}, samples = {} },
	}
end

-- A DataStore that copies what it holds, like the real one, and fails `failures` times first.
local function fakeBackend(failures: number): (any, { [string]: any })
	local data: { [string]: any } = {}
	local left = failures
	local function mayFail()
		if left > 0 then
			left -= 1
			error("the service is unavailable")
		end
	end
	local backend = {}
	function backend:GetAsync(key: string): any
		mayFail()
		assert(#key <= 50, "DataStore keys have at most 50 characters")
		return TestKit.deepCopy(data[key])
	end
	function backend:UpdateAsync(key: string, change: (any) -> any): any
		mayFail()
		assert(#key <= 50, "DataStore keys have at most 50 characters")
		data[key] = TestKit.deepCopy(change(TestKit.deepCopy(data[key])))
		return data[key]
	end
	return backend, data
end

local function noWait() end

return {
	{
		name = "accepts a normal report",
		run = function()
			local result = ReportRules.parse(submission())
			TestKit.equal(result.ok, true)
			local value = (result :: any).value
			TestKit.equal(value.description, "The car got stuck on the lift")
			TestKit.equal(value.client.numbers.fps, 60)
			TestKit.equal(value.client.words.device, "Computer")
		end,
	},
	{
		name = "refuses reports without a known topic, severity or description",
		run = function()
			TestKit.equal(problemOf(nil), "InvalidReport")
			TestKit.equal(problemOf("text"), "InvalidReport")
			local report = submission()
			report.category = "Hacking"
			TestKit.equal(problemOf(report), "InvalidCategory")
			report = submission()
			report.severity = {}
			TestKit.equal(problemOf(report), "InvalidSeverity")
			report = submission()
			report.description = "   a   "
			TestKit.equal(problemOf(report), "DescriptionTooShort")
			report.description = 12345678
			TestKit.equal(problemOf(report), "DescriptionTooShort")
		end,
	},
	{
		name = "survives hostile diagnostics and keeps only known fields",
		run = function()
			local report = submission()
			report.client = {
				numbers = { fps = 0 / 0, pingMs = math.huge, memoryMb = "9", admin = 1, gear = 3 },
				words = { device = string.rep("x", 5000), role = "owner", input = 7 },
				logs = { 5, "real", {}, string.rep("y", 5000) },
				samples = { { 1, "a", 0 / 0 }, "no", { 2 } },
			}
			local result = ReportRules.parse(report) :: any
			TestKit.equal(result.ok, true)
			local client = result.value.client
			TestKit.equal(client.numbers.fps, nil, "nan")
			TestKit.equal(client.numbers.pingMs, nil, "inf")
			TestKit.equal(client.numbers.memoryMb, nil, "text")
			TestKit.equal(client.numbers.admin, nil, "unknown number")
			TestKit.equal(client.numbers.gear, 3)
			TestKit.equal(client.words.role, nil, "unknown word")
			TestKit.isTrue(#client.words.device <= 60, "words are short")
			TestKit.equal(#client.logs, 2)
			TestKit.isTrue(#client.logs[2] <= DevToolsConfig.report.maxLogLength, "logs are short")
			TestKit.equal(#client.samples, 1, "stops at the first broken sample")
			TestKit.equal(#client.samples[1], #ReportRules.SAMPLE_FIELDS)
			for _, client_ in
				{ 5, "x", { samples = 3, logs = "x", numbers = 1, words = false } } :: { any }
			do
				report.client = client_
				TestKit.equal(ReportRules.parse(report).ok, true)
			end
		end,
	},
	{
		name = "caps how much a report can hold",
		run = function()
			local report = submission()
			report.description = string.rep("d", 100000)
			report.details = string.rep("e", 100000)
			report.client.samples = {}
			for _ = 1, 5000 do
				table.insert(report.client.samples, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 })
				table.insert(report.client.logs, "line")
			end
			local value = (ReportRules.parse(report) :: any).value
			local recorder = DevToolsConfig.recorder
			TestKit.equal(#value.description, DevToolsConfig.report.maxDescription)
			TestKit.equal(#value.details, DevToolsConfig.report.maxDetails)
			TestKit.equal(#value.client.samples, recorder.seconds * recorder.samplesPerSecond)
			TestKit.equal(#value.client.logs, DevToolsConfig.report.maxLogLines)
		end,
	},
	{
		name = "cleans text without breaking letters",
		run = function()
			TestKit.equal(ReportRules.cleanText("  hi\0\7there \n", 50), "hi  there")
			TestKit.equal(ReportRules.cleanText("two\nlines\tok", 50), "two\nlines ok")
			TestKit.equal(ReportRules.cleanText("ñandú", 50), "ñandú")
			-- "ñ" takes two bytes, so a cut at one byte leaves nothing of it.
			TestKit.equal(ReportRules.cleanText("añ", 2), "a")
			TestKit.equal(ReportRules.cleanText("ok\255\254", 50), "ok")
			TestKit.equal(ReportRules.cleanText(nil, 50), "")
		end,
	},
	{
		name = "report numbers are valid, sortable and recognised",
		run = function()
			local function low(minimum: number): number
				return minimum
			end
			local id = ReportRules.makeId(NOW, low)
			TestKit.equal(ReportRules.isId(id), true, id)
			TestKit.isTrue(ReportRules.makeId(NOW + 1, low) > id, "later sorts later")
			for _, value in { "", "R1", id .. "X", "../" .. id, 5, {} } :: { any } do
				TestKit.equal(ReportRules.isId(value), false, tostring(value))
			end
		end,
	},
	{
		name = "filters and searches summaries",
		run = function()
			local summary = makeReport(NOW, "A").summary
			TestKit.equal(ReportRules.matches(summary, {}), true)
			TestKit.equal(ReportRules.matches(summary, { category = "Visual" }), false)
			TestKit.equal(
				ReportRules.matches(summary, { status = "Open", severity = "Minor" }),
				true
			)
			TestKit.equal(ReportRules.matches(summary, { search = "tester" }), true)
			TestKit.equal(ReportRules.matches(summary, { search = summary.id }), true)
			TestKit.equal(ReportRules.matches(summary, { search = "%a+" }), false, "not a pattern")
		end,
	},
	{
		name = "works without a DataStore and never says it saved",
		run = function()
			local store = ReportStore.new(nil, 10, noWait)
			local report = makeReport(NOW, "A")
			store.add(report)
			TestKit.equal(store.save(report.summary.id, 3), false)
			TestKit.equal(store.isSaved(report.summary.id), false)
			local list, couldRead = store.list(NOW, 3)
			TestKit.equal(#list, 1)
			TestKit.equal(couldRead, false)
			TestKit.equal(store.get(report.summary.id), report)
			local isChanged, isSaved = store.setStatus(report.summary.id, "Fixed")
			TestKit.equal(isChanged, true)
			TestKit.equal(isSaved, false)
		end,
	},
	{
		name = "another server can read what was saved",
		run = function()
			local backend = fakeBackend(0)
			local first = ReportStore.new(backend, 10, noWait)
			local today, yesterday = makeReport(NOW, "A"), makeReport(NOW - 86400, "B")
			for _, report in { today, yesterday } do
				first.add(report)
				TestKit.equal(first.save(report.summary.id, 1), true)
			end
			local second = ReportStore.new(backend, 10, noWait)
			local list, couldRead = second.list(NOW, 3)
			TestKit.equal(couldRead, true)
			TestKit.equal(#list, 2)
			TestKit.equal(list[1].id, today.summary.id, "newest first")
			TestKit.equal(#second.list(NOW, 1), 1, "only today")
			local found = second.get(yesterday.summary.id) :: ReportRules.Report
			TestKit.equal(found.description, "Stuck")
			local _, isSaved = second.setStatus(yesterday.summary.id, "Fixed")
			TestKit.equal(isSaved, true)
			local third = ReportStore.new(backend, 10, noWait)
			TestKit.equal(third.list(NOW, 3)[2].status, "Fixed")
		end,
	},
	{
		name = "tries again after a failure, and saving twice keeps one copy",
		run = function()
			local backend, data = fakeBackend(2)
			local waits = 0
			local store = ReportStore.new(backend, 10, function()
				waits += 1
			end)
			local report = makeReport(NOW, "A")
			store.add(report)
			TestKit.equal(store.save(report.summary.id, 1), false, "first try")
			TestKit.equal(store.save(report.summary.id, 3), true, "with retries")
			TestKit.equal(waits, 1)
			store.save(report.summary.id, 1)
			TestKit.equal(#data[`day_{ReportRules.dayOf(NOW)}`], 1)
		end,
	},
	{
		name = "remembers only the newest reports",
		run = function()
			local store = ReportStore.new(nil, 2, noWait)
			for index, letter in { "A", "B", "C" } do
				store.add(makeReport(NOW + index, letter))
			end
			TestKit.equal(#store.list(NOW, 1), 2)
			TestKit.equal(store.get(makeReport(NOW + 1, "A").summary.id), nil)
		end,
	},
}
