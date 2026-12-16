local ConfigValidator = require("../../src/shared/Config/ConfigValidator")
local DevToolsConfig = require("../../src/shared/Config/DevToolsConfig")
local DevToolsRules = require("../../src/shared/DevTools/DevToolsRules")
local HandlingConfig = require("../../src/shared/Config/HandlingConfig")
local PlaceRules = require("../../src/shared/DevTools/PlaceRules")
local RemoteDefinitions = require("../../src/shared/Network/RemoteDefinitions")
local RingBuffer = require("../../src/shared/DevTools/RingBuffer")
local TestKit = require("../TestKit")
local TestRunner = require("../../src/shared/DevTools/TestRunner")
local TuningRules = require("../../src/shared/DevTools/TuningRules")

local OWNER, DEVELOPER, PLAYER = 1, 2, 3

local function switches(value: boolean): DevToolsRules.Switches
	return {
		EnableDevToolkit = value,
		EnableDevOverlay = value,
		EnablePlaytestFeedback = value,
		EnableAutomatedTestTools = value,
		EnableExternalFeedbackWebhook = value,
	}
end

local function list(): DevToolsRules.DeveloperList
	return { userIds = { DEVELOPER }, includesOwner = true, includesStudio = true }
end

local function runTest(run: (TestRunner.Context) -> (), errors: { string }?): TestRunner.Result
	return TestRunner.run("sample", run, os.clock, function()
		return errors or {}
	end)
end

return {
	{
		name = "the configuration in the game is valid",
		run = function()
			local problems = ConfigValidator.validateDevTools(DevToolsConfig)
			TestKit.equal(table.concat(problems, "; "), "")
		end,
	},
	{
		name = "refuses a broken switch, limit, tuning range and a pasted webhook address",
		run = function()
			local broken = TestKit.deepCopy(DevToolsConfig)
			broken.EnableDevToolkit = "yes" :: any
			broken.report.keptOnServer = 0
			broken.tunables[1].min = 1.5
			broken.report.webhookSecret = "https://example.test/hook"
			local problems = ConfigValidator.validateDevTools(broken)
			TestKit.hasMessage(problems, "EnableDevToolkit must be true or false")
			TestKit.hasMessage(problems, "keptOnServer")
			TestKit.hasMessage(problems, "its range must include 1")
			TestKit.hasMessage(problems, "must be a secret's name")
		end,
	},
	{
		name = "the master switch turns off every developer tool but not feedback",
		run = function()
			local off = switches(true)
			off.EnableDevToolkit = false
			TestKit.equal(DevToolsRules.isOn(off, "Toolkit"), false)
			TestKit.equal(DevToolsRules.isOn(off, "Overlay"), false)
			TestKit.equal(DevToolsRules.isOn(off, "Tests"), false)
			TestKit.equal(DevToolsRules.isOn(off, "Feedback"), true)
			TestKit.equal(DevToolsRules.isDeveloper(off, list(), OWNER, OWNER, true), false)
			TestKit.equal(DevToolsRules.isDeveloper(off, list(), DEVELOPER, OWNER, false), false)
		end,
	},
	{
		name = "a missing switch counts as off",
		run = function()
			for _, feature in { "Toolkit", "Overlay", "Tests", "Feedback", "Webhook", "Nonsense" } do
				TestKit.equal(DevToolsRules.isOn({} :: any, feature :: any), false, feature)
			end
		end,
	},
	{
		name = "only the owner, listed people and Studio count as developers",
		run = function()
			local on = switches(true)
			TestKit.equal(DevToolsRules.isDeveloper(on, list(), OWNER, OWNER, false), true, "owner")
			TestKit.equal(DevToolsRules.isDeveloper(on, list(), DEVELOPER, OWNER, false), true)
			TestKit.equal(
				DevToolsRules.isDeveloper(on, list(), PLAYER, OWNER, false),
				false,
				"player"
			)
			TestKit.equal(DevToolsRules.isDeveloper(on, list(), PLAYER, nil, false), false, "group")
			TestKit.equal(DevToolsRules.isDeveloper(on, list(), 0, 0, false), false, "unpublished")
			TestKit.equal(
				DevToolsRules.isDeveloper(on, list(), PLAYER, OWNER, true),
				true,
				"Studio"
			)
		end,
	},
	{
		name = "a name in the developer list is reported",
		run = function()
			local names = list()
			names.userIds = { "Builderman" :: any }
			TestKit.hasMessage(DevToolsRules.validateList(names), "must be a UserId")
		end,
	},
	{
		name = "the toolkit's remotes are declared and limited",
		run = function()
			for _, name in { "GetToolkitInfo", "DevCommand", "SubmitReport" } do
				local definition = RemoteDefinitions[name]
				TestKit.isTrue(definition ~= nil, `{name} is declared`)
				TestKit.isTrue(
					definition.burst >= 1 and definition.perSecond > 0,
					`{name} is limited`
				)
			end
			TestKit.isTrue(RemoteDefinitions.SubmitReport.perSecond <= 0.1, "reports are rare")
		end,
	},
	{
		name = "tuning stays inside its limits and refuses broken numbers",
		run = function()
			local speed = TuningRules.find("topSpeed") :: DevToolsConfig.Tunable
			TestKit.equal(TuningRules.clamp(speed, 100), speed.max)
			TestKit.equal(TuningRules.clamp(speed, -100), speed.min)
			TestKit.equal(TuningRules.clamp(speed, 1.004), 1)
			for _, value in { 0 / 0, math.huge, -math.huge, "1", {} } :: { any } do
				TestKit.equal(TuningRules.clamp(speed, value), nil)
			end
			TestKit.equal(TuningRules.find("walkSpeed"), nil)
			TestKit.equal(TuningRules.find(nil), nil)
		end,
	},
	{
		name = "tuning changes a copy and never HandlingConfig",
		run = function()
			for id, handling in HandlingConfig do
				local before = TestKit.deepCopy(handling)
				local tuned = TuningRules.apply(handling, {
					topSpeed = 0.5,
					brakes = 2,
					grip = 1.5,
					stiffness = 1.4,
					damping = 1.5,
					steering = 1.5,
				})
				TestKit.equal(tuned.engine.maxSpeed, before.engine.maxSpeed / 2, id)
				TestKit.equal(tuned.brakes.force, before.brakes.force * 2, id)
				TestKit.isTrue(tuned.suspension.damping <= 1, `{id} damping stays stable`)
				for group, values in before :: any do
					if type(values) == "table" then
						for name, value in values do
							if type(value) == "table" then
								continue
							end
							TestKit.equal(
								(handling :: any)[group][name],
								value,
								`{id}.{group}.{name}`
							)
						end
					end
				end
			end
		end,
	},
	{
		name = "reading tuning ignores unusable attributes and gravity",
		run = function()
			local stored: { [string]: any } = {
				DevTuning_grip = 1.2,
				DevTuning_brakes = "fast",
				DevTuning_gravity = 2,
			}
			local values = TuningRules.read(function(name)
				return stored[name]
			end)
			TestKit.equal(values.grip, 1.2)
			TestKit.equal(values.brakes, 1)
			TestKit.equal(values.gravity, nil)
		end,
	},
	{
		name = "the ring buffer keeps the newest entries in order",
		run = function()
			local buffer = RingBuffer.new(3)
			TestKit.equal(#buffer.list(), 0)
			for value = 1, 5 do
				buffer.push(value)
			end
			TestKit.equal(table.concat(buffer.list(), ","), "3,4,5")
			buffer.push(6)
			TestKit.equal(table.concat(buffer.list(), ","), "4,5,6")
			buffer.clear()
			buffer.push(7)
			TestKit.equal(table.concat(buffer.list(), ","), "7")
		end,
	},
	{
		name = "coordinates survive being copied and pasted",
		run = function()
			local command = PlaceRules.toCommand(120.04, -3.5, 0)
			TestKit.equal(command, "/teleport 120.0 -3.5 0.0")
			for _, text in { command, "120 -3.5 0", "120, -3.5, 0", "  /tp 120 -3.5 0 " } do
				local at = PlaceRules.parse(text) :: PlaceRules.Coordinates
				TestKit.isTrue(at ~= nil, text)
				TestKit.equal(at.x, 120)
				TestKit.equal(at.y, -3.5)
				TestKit.equal(at.z, 0)
			end
		end,
	},
	{
		name = "unusable coordinates are refused",
		run = function()
			local bad: { any } =
				{ "", "1 2", "1 2 3 4", "a b c", "1 2 nan", "1 2 inf", "1e9 0 0", 5 }
			table.insert(bad, string.rep("1 ", 500))
			for _, text in bad do
				TestKit.equal(PlaceRules.parse(text), nil, tostring(text))
			end
		end,
	},
	{
		name = "rooms are found by position, and outdoors has no ceiling",
		run = function()
			local rooms: { PlaceRules.Room } = {
				{ id = "Lobby", name = "Lobby", min = { -10, 0, -10 }, max = { 10, 20, 10 } },
				{ id = "Apron", name = "Apron", min = { -10, 0, -30 }, max = { 10, 0, -10 } },
			}
			local lobby = PlaceRules.roomAt(rooms, 0, 3, 0)
			local apron = PlaceRules.roomAt(rooms, 0, 3, -20)
			TestKit.equal(lobby and lobby.id, "Lobby")
			TestKit.equal(apron and apron.id, "Apron")
			TestKit.equal(PlaceRules.roomAt(rooms, 0, 25, 0), nil, "on the roof")
			TestKit.equal(PlaceRules.roomAt(rooms, 50, 3, 0), nil, "outside")
		end,
	},
	{
		name = "a test passes only when it checked something and all of it held",
		run = function()
			local passed = runTest(function(test)
				test.check(true, "works")
			end)
			TestKit.equal(passed.status, "Passed")
			local empty = runTest(function() end)
			TestKit.equal(empty.status, "NotTested")
			local failed = runTest(function(test)
				test.check(false, "the door opens")
				test.check(true, "works")
			end)
			TestKit.equal(failed.status, "Failed")
			TestKit.equal(failed.detail, "the door opens")
		end,
	},
	{
		name = "a crash, a logged error and a failed need all fail a test",
		run = function()
			local crashed = runTest(function(test)
				test.check(true, "works")
				error("boom")
			end)
			TestKit.equal(crashed.status, "Failed")
			TestKit.hasMessage({ crashed.detail }, "boom")
			local logged = runTest(function(test)
				test.check(true, "works")
			end, { "nil value" })
			TestKit.equal(logged.status, "Failed")
			TestKit.hasMessage({ logged.detail }, "nil value")
			local reached = false
			local stopped = runTest(function(test)
				test.need(false, "a car spawns")
				reached = true
			end)
			TestKit.equal(stopped.status, "Failed")
			TestKit.equal(stopped.detail, "a car spawns")
			TestKit.equal(reached, false)
		end,
	},
	{
		name = "a skipped test is not a pass, and a failure before it still counts",
		run = function()
			local skipped = runTest(function(test)
				test.skip("needs two players")
			end)
			TestKit.equal(skipped.status, "Skipped")
			TestKit.equal(skipped.detail, "needs two players")
			local failed = runTest(function(test)
				test.check(false, "works")
				test.skip("no reason")
			end)
			TestKit.equal(failed.status, "Failed")
		end,
	},
}
