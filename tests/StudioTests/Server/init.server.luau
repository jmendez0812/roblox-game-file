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

-- MultiplayerTests ends by kicking the second player, so two-player tests of later suites
-- would find one player. Suites with two-player tests come before it.
local SUITES = {
	"CarTests",
	"GarageTests",
	"ToolkitTests",
	"LobbyTests",
	"LiftTests",
	"MultiplayerTests",
	"SwitchTests",
}
local JOIN_SECONDS = 60
local PLAN_PART = 12
local ALIVE_SECONDS = 15
-- Studio cuts lines of about 1000 characters, and a cut line cannot be read back.
local DETAIL_LENGTH = 600
-- A slow Studio makes tests fail that would pass. See the agent.
local QUICK_SECONDS = 2
local SLOW_SECONDS = 1
local WAIT_SECONDS = 600
local ATTEMPTS = 3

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

-- With several players only one window can be the active one, so those tests allow for slow ones.
local isSpeedChecked = session.players == 1

-- Waits until the game runs at full speed. False if it never does.
local function waitForSpeed(player: Player): boolean
	if not isSpeedChecked then
		return true
	end
	local started = os.clock()
	local isTold = false
	while Harness.call(player, 30, "speed").quick < QUICK_SECONDS do
		local waited = os.clock() - started
		if waited > WAIT_SECONDS then
			return false
		elseif waited > QUICK_SECONDS * 2 and not isTold then
			isTold = true
			say({ kind = "slow" })
		end
		task.wait(0.5)
	end
	if isTold then
		say({ kind = "quick" })
	end
	Harness.call(player, 30, "forgetSlow")
	return true
end

-- Runs a test, and again if it failed while Studio was slow. Nil if Studio stays slow.
local function runAtSpeed(player: Player, id: string): any
	for attempt = 1, ATTEMPTS do
		if not waitForSpeed(player) then
			return nil
		end
		say({ kind = "begin", id = id })
		local result = Harness.run(player, id) :: any
		if not isSpeedChecked or result.status ~= "Failed" then
			return result
		end
		local slow = Harness.call(player, 30, "speed").slow
		if slow < SLOW_SECONDS then
			return result
		elseif attempt == ATTEMPTS then
			result.status = "NotTested"
			result.detail = string.format("Studio was slow for %.0f s. ", slow) .. result.detail
			return result
		end
	end
	return nil
end

local deadline = os.clock() + JOIN_SECONDS
while not Harness.areReady(session.players) and os.clock() < deadline do
	task.wait(0.2)
end
if Harness.areReady(session.players) then
	local first = Harness.players()[1]
	for _, test in chosen do
		local result = runAtSpeed(first, test.id)
		if not result then
			say({ kind = "problem", text = "Studio stayed slow, so the rest was not tested" })
			break
		end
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
