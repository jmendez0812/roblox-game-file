--[[
	Runs the tests that need a running game. `lune run scripts/studio-test` adds this folder to its
	own copy of the place; the game's project never includes it.

	The tests join the list in the developer panel, so in that copy they can also be run one by one
	with F4. They start by themselves only when the script asked for them.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local Harness = require("@self/Harness")

local SUITES = { "CarTests", "GarageTests", "ToolkitTests", "MultiplayerTests", "SwitchTests" }
local JOIN_SECONDS = 60
local PLAN_PART = 12
local ALIVE_SECONDS = 15
-- Studio cuts lines of about 1000 characters, and a cut line cannot be read back.
local DETAIL_LENGTH = 600

Harness.start()
for _, suite in SUITES do
	((require)(script:FindFirstChild(suite) :: any) :: any)()
end

local StudioTestService = game:GetService("StudioTestService") :: any
local session = StudioTestService:GetTestArgs()
if type(session) ~= "table" or type(session.tests) ~= "string" then
	return
end

local function say(message: { [string]: any })
	message.run = session.run
	print(`[StudioTest] {HttpService:JSONEncode(message)}`)
end

local chosen = Harness.choose(session)
local ids: { string } = {}
for _, test in chosen do
	table.insert(ids, test.id)
end
-- In parts, because Studio cuts long lines.
for first = 1, #ids, PLAN_PART do
	say({ kind = "plan", tests = table.move(ids, first, first + PLAN_PART - 1, 1, {}) })
end
-- So the script can tell a long test from a Studio that hangs.
task.spawn(function()
	while task.wait(ALIVE_SECONDS) do
		say({ kind = "alive" })
	end
end)

local deadline = os.clock() + JOIN_SECONDS
while not Harness.areReady(session.players) and os.clock() < deadline do
	task.wait(0.2)
end
if Harness.areReady(session.players) then
	local first = Harness.players()[1]
	for _, test in chosen do
		say({ kind = "begin", id = test.id })
		local result = Harness.run(first, test.id)
		say({
			kind = "result",
			id = test.id,
			group = test.group,
			name = test.name,
			status = result.status,
			seconds = result.seconds,
			detail = string.sub(result.detail, 1, DETAIL_LENGTH),
		})
	end
else
	local count = #Players:GetPlayers()
	say({ kind = "problem", text = `{count} of {session.players} players were ready` })
end
-- Lets the last lines reach the log file.
task.wait(0.5)
StudioTestService:EndTest("done")
