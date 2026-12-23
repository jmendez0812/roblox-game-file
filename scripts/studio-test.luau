--[[
	Plays the game in Roblox Studio by itself and reports what works.

	Usage: lune run scripts/studio-test [what]
	  parked                   stationary release smoke test (default)
  all                      legacy driving regression suites
	  garage | track | toolkit | lobby  one group of tests
	  multiplayer              two players in one server
	  switches                 the toolkit switched off, and with broken settings
	  <vehicle id>             everything about one car, for example tuner_coupe_01
	  <start of a test id>     for example track.tuner_coupe_01.full_lap
	  place                    only builds build/studio-test/manual.rbxl, whose F4 panel has every test

	It needs Windows, Roblox Studio and a signed-in Studio. It opens its own Studio windows and closes
	them afterwards; leave them alone while it runs. The report goes to build/studio-test/report.md.
	The exit code is 1 unless every planned test ran and passed.
]]

local datetime = require("@lune/datetime")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local StudioApp = require("./studio/StudioApp")
local TestPlace = require("./studio/TestPlace")
local TestReport = require("./studio/TestReport")

local PLUGIN = "AutomotiveShowdownStudioTest.rbxm"
local REPORT = "build/studio-test/report"
local POLL_SECONDS = 2
-- A running test says it is alive every 15 seconds.
local SILENCE_SECONDS = 150
local TEST_SECONDS = 900
local ACTIVATE_SECONDS = 10

type Batch = { name: string, change: string?, sessions: { { name: string, players: number } } }
local BATCHES: { Batch } = {
	{
		name = "game",
		sessions = { { name = "solo", players = 1 }, { name = "multi", players = 2 } },
	},
	{ name = "disabled", change = "disabled", sessions = { { name = "disabled", players = 1 } } },
	{ name = "broken", change = "broken", sessions = { { name = "broken", players = 1 } } },
}

-- The kinds of session that can hold the wanted tests. Looking in the others would only cost time.
local function sessionsFor(wanted: string): { [string]: boolean }
	if wanted == "all" then
		return { solo = true, multi = true, disabled = true, broken = true }
	elseif wanted == "switches" then
		return { disabled = true, broken = true }
	end
	for name, start in { multi = "multi", disabled = "disabled", broken = "broken" } do
		if string.sub(wanted, 1, #start) == start then
			return { [name] = true }
		end
	end
	return { solo = true }
end

local wanted = string.lower(process.args[1] or "parked")
if wanted == "vehicle" then
	wanted = string.lower(process.args[2] or "")
end
if wanted == "" then
	print("Name a vehicle, for example: lune run scripts/studio-test vehicle tuner_coupe_01")
	process.exit(1)
end
TestPlace.prepare()
if wanted == "place" then
	print(`Ready: {TestPlace.build("manual")}`)
	process.exit(0)
end

local state = TestReport.new()
local started = os.clock()

local function take(line: string)
	local succeeded, message = pcall(serde.decode, "json" :: "json", line)
	if not succeeded then
		table.insert(
			state.problems,
			`a line of the log could not be read: {string.sub(line, 1, 80)}`
		)
		return
	end
	TestReport.add(state, message)
	if message.kind == "session" then
		print(`\n{message.name}: {message.players} player(s)`)
	elseif message.kind == "result" then
		local label = TestReport.label(message.status)
		print(string.format("  %-10s %6.1f s  %s", label, message.seconds, message.id))
		if message.status ~= "Passed" then
			print(`             {message.detail}`)
		end
	elseif message.kind == "slow" then
		print("  WAITING    Studio is slow: click the test window, or leave the PC alone")
	elseif message.kind == "problem" then
		print(`  PROBLEM    {message.text}`)
	end
end

local function runBatch(batch: Batch, sessions: { any })
	local run = `{batch.name}-{os.time()}-{math.random(1000, 9999)}`
	for _, session in sessions do
		session.run = run
	end
	local change = batch.change
	if
		batch.name == "game"
		and not string.match(wanted, "^parked")
		and not string.match(wanted, "^lobby")
		and not string.match(wanted, "^multi.lobby")
		and not string.match(wanted, "^multi.round")
		and wanted ~= "multi.lifts"
		and wanted ~= "multi.broadcast"
	then
		change = "driving"
	end
	local path = TestPlace.build(batch.name, change, { run = run, sessions = sessions })
	state.isDone, state.isSlow, state.current = false, false, nil
	local app = StudioApp.open(path, run)
	local lastWord, testStarted, current = os.clock(), os.clock(), nil :: string?
	local activated = 0
	while not state.isDone do
		task.wait(POLL_SECONDS)
		local lines = app.read()
		for _, line in lines do
			take(line)
		end
		local now = os.clock()
		if #lines > 0 then
			lastWord = now
		end
		if state.current ~= current then
			current, testStarted = state.current, now
		end
		if state.isSlow and now - activated > ACTIVATE_SECONDS then
			activated = now
			app.activate()
		end
		local problem = nil
		if now - lastWord > SILENCE_SECONDS then
			problem = `Studio was silent for {SILENCE_SECONDS} seconds`
		elseif current and now - testStarted > TEST_SECONDS then
			problem = `{current} ran for more than {TEST_SECONDS} seconds`
		elseif now - lastWord > 20 and not app.isOpen() then
			problem = "Studio was closed"
		end
		if problem then
			table.insert(state.problems, `{batch.name}: {problem}`)
			print(`  PROBLEM    {problem}`)
			break
		end
	end
	app.close()
end

local pluginPath = StudioApp.pluginPath(PLUGIN)
assert(not fs.isFile(pluginPath), "Studio test plugin already exists")
TestPlace.plugin(pluginPath)
local succeeded, problem = pcall(function()
	local sessionNames = sessionsFor(wanted)
	for _, batch in BATCHES do
		local sessions = {}
		for _, session in batch.sessions do
			if sessionNames[session.name] then
				table.insert(sessions, {
					name = if wanted == "multi.broadcast" then "broadcast" else session.name,
					players = if wanted == "multi.broadcast" then 3 else session.players,
					tests = wanted,
				})
			end
		end
		if #sessions > 0 then
			runBatch(batch, sessions)
		end
	end
end)
fs.removeFile(pluginPath)
if not succeeded then
	table.insert(state.problems, tostring(problem))
	print(tostring(problem))
end
if #state.entries == 0 then
	table.insert(state.problems, `no test matches "{wanted}", or none could start`)
end

local commit = process.exec("git", { "describe", "--always", "--dirty" })
fs.writeFile(
	`{REPORT}.md`,
	TestReport.markdown(state, {
		`Tests: {wanted}`,
		`Date: {datetime.now():toIsoDate()}`,
		`Version: {if commit.ok then string.gsub(commit.stdout, "%s+$", "") else "unknown"}`,
		string.format("Time: %.0f minutes", (os.clock() - started) / 60),
	})
)
fs.writeFile(
	`{REPORT}.json`,
	serde.encode("json", { tests = state.entries, problems = state.problems }, true)
)
print(`\n{TestReport.summary(state)}`)
for _, text in state.problems do
	print(`Problem: {text}`)
end
print(`Report: {REPORT}.md`)
process.exit(if TestReport.isGood(state) then 0 else 1)
