local ProjectScan = require("../../scripts/health/ProjectScan")
local TestKit = require("../TestKit")
local TestReport = require("../../scripts/studio/TestReport")

-- Put together here, so that the health check does not find them in this file.
local WEBHOOK = "https://discord" .. ".com/api/webhooks/" .. "123456/abcDEF_123"
local TOKEN = "gh" .. "p_" .. string.rep("a1", 18)

local function planned(...: string)
	local state = TestReport.new()
	TestReport.add(state, { kind = "session", name = "solo", players = 1 })
	TestReport.add(state, { kind = "plan", tests = { ... } })
	return state
end

local function finish(state: any, id: string, status: string)
	TestReport.add(state, { kind = "begin", id = id })
	TestReport.add(state, {
		kind = "result",
		id = id,
		group = "Garage",
		name = `About {id}`,
		status = status,
		seconds = 1,
		detail = "a | b",
	})
end

return {
	{
		name = "the report passes only when every planned test ran",
		run = function()
			local state = planned("a", "b")
			finish(state, "a", "Passed")
			TestKit.equal(TestReport.isGood(state), false, "b did not run")
			TestKit.equal(TestReport.count(state).NotTested, 1, "not tested")
			finish(state, "b", "Passed")
			TestKit.equal(TestReport.isGood(state), true, "both passed")
			TestReport.add(state, { kind = "problem", text = "Studio was closed" })
			TestKit.equal(TestReport.isGood(state), false, "a problem spoils the run")
			TestKit.equal(TestReport.isGood(TestReport.new()), false, "nothing ran")
		end,
	},
	{
		name = "a test that started and never finished is not tested",
		run = function()
			local state = planned("a")
			TestReport.add(state, { kind = "begin", id = "a" })
			local text = TestReport.markdown(state, {})
			TestKit.isTrue(string.find(text, "## NOT TESTED (1)", 1, true) ~= nil, "its heading")
			TestKit.isTrue(string.find(text, "never finished", 1, true) ~= nil, "its reason")
		end,
	},
	{
		name = "waiting for a slow Studio does not count as testing",
		run = function()
			local state = planned("a")
			TestReport.add(state, { kind = "begin", id = "a" })
			TestReport.add(state, { kind = "slow" })
			TestKit.equal(state.isSlow, true, "it waits")
			TestKit.equal(state.current, nil, "no test is running")
			TestReport.add(state, { kind = "quick" })
			TestKit.equal(state.isSlow, false, "it goes on")
			TestKit.equal(TestReport.isGood(state), false, "a still has to run")
		end,
	},
	{
		name = "failures and unknown states are never shown as passes",
		run = function()
			local state = planned("a", "b")
			finish(state, "a", "Failed")
			finish(state, "b", "Strange")
			TestKit.equal(
				TestReport.summary(state),
				"0 PASS, 1 FAIL, 0 SKIPPED, 1 NOT TESTED",
				"counts"
			)
			TestKit.isTrue(
				string.find(TestReport.markdown(state, {}), "a / b", 1, true) ~= nil,
				"a detail cannot break the table"
			)
		end,
	},
	{
		name = "secrets are found, and not repeated",
		run = function()
			for _, secret in { WEBHOOK, TOKEN } do
				local problems =
					ProjectScan.secrets({ { path = "src/a.luau", text = `\nx = "{secret}"` } })
				TestKit.equal(#problems, 1, "found")
				TestKit.isTrue(string.find(problems[1], "src/a.luau:2", 1, true) ~= nil, "where")
				TestKit.isTrue(string.find(problems[1], secret, 1, true) == nil, "kept quiet")
			end
			local fine =
				{ { path = "a.md", text = "Use discord.com and the PlaytestReportWebhook secret" } }
			TestKit.equal(#ProjectScan.secrets(fine), 0, "ordinary text")
		end,
	},
	{
		name = "dangerous calls are refused in the game only",
		run = function()
			local text = "loadstring" .. "('x')()"
			TestKit.equal(
				#ProjectScan.forbidden({ { path = "src/a.luau", text = text } }),
				1,
				"game"
			)
			TestKit.equal(
				#ProjectScan.forbidden({ { path = "tests/a.luau", text = text } }),
				0,
				"test"
			)
		end,
	},
	{
		name = "a remote needs a handler and a description",
		run = function()
			local server = { { path = "src/server/A.luau", text = `bind("Known", run)` } }
			TestKit.equal(#ProjectScan.remotes({ "Known" }, server, "Known: ..."), 0, "complete")
			TestKit.equal(#ProjectScan.remotes({ "Lost" }, server, ""), 2, "neither")
		end,
	},
}
