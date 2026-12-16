--[[
	Runs the server's tests and shows why any of them failed.
]]

local DevClient = require("../DevClient")
local Elements = require("../../UI/Elements")
local PageKit = require("./PageKit")
local ToolkitUi = require("../ToolkitUi")

type Row = { id: string, name: string, button: TextButton, detail: TextLabel }
type Look = { word: string, color: Color3 }

local RUNNING: Look = { word = "RUNNING", color = Elements.Colors.accent }
local NOT_TESTED: Look = { word = "NOT TESTED", color = Elements.Colors.mutedText }
local LOOKS: { [string]: Look } = {
	Passed = { word = "PASS", color = Color3.fromRGB(96, 235, 130) },
	Failed = { word = "FAIL", color = Elements.Colors.danger },
	Skipped = { word = "SKIPPED", color = Color3.fromRGB(255, 214, 80) },
	NotTested = NOT_TESTED,
}

local TestsPage = {}

local function show(row: Row, look: Look, detail: string)
	row.button.Text = `{look.word}   {row.name}`
	row.button.TextColor3 = look.color
	row.detail.Text = detail
	row.detail.Visible = detail ~= ""
end

local function run(row: Row): Look
	show(row, RUNNING, "")
	local result = DevClient.call("runTest", { test = row.id })
	if not result.ok then
		show(row, NOT_TESTED, DevClient.explain(result.error))
		return NOT_TESTED
	end
	local look = LOOKS[result.value.status] or NOT_TESTED
	show(row, look, `{result.value.detail} ({result.value.seconds} s)`)
	return look
end

function TestsPage.build(page: Instance, panel: PageKit.Panel): PageKit.Page
	local rows: { Row } = {}
	local isRunning = false

	local function runAll(list: { Row })
		if isRunning then
			panel.say(DevClient.explain("TestIsRunning"), true)
			return
		end
		isRunning = true
		panel.say("Testing. Your character and car may move around.")
		local passed, failed = 0, 0
		for _, row in list do
			local look = run(row)
			passed += if look == LOOKS.Passed then 1 else 0
			failed += if look == LOOKS.Failed then 1 else 0
		end
		isRunning = false
		local other = #list - passed - failed
		panel.say(`{passed} passed, {failed} failed, {other} without a verdict.`, failed > 0)
	end

	ToolkitUi.text(
		page,
		"These replace your car and move you around. The tests that drive cars run in Studio:"
			.. " lune run scripts/studio-test"
	)
	ToolkitUi.action(ToolkitUi.flow(page), "Run all", function()
		runAll(rows)
	end)
	local list = ToolkitUi.group(page)

	local function addRow(id: string, name: string)
		local row: Row
		local button = Elements.button({
			Name = id,
			LayoutOrder = #list:GetChildren() + 1,
			Size = UDim2.new(1, 0, 0, ToolkitUi.ROW_HEIGHT),
			TextSize = 15,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = list,
		}, function()
			runAll({ row })
		end)
		Elements.create("UIPadding", { PaddingLeft = UDim.new(0, 12), Parent = button })
		row = { id = id, name = name, button = button, detail = ToolkitUi.text(list, "") }
		show(row, NOT_TESTED, "")
		table.insert(rows, row)
	end

	local isLoaded = false
	return {
		onShown = function()
			if isLoaded then
				return
			end
			local result = DevClient.call("tests")
			if not result.ok then
				panel.say(DevClient.explain(result.error), true)
				return
			end
			isLoaded = true
			local group = ""
			for _, test in result.value do
				if test.group ~= group then
					group = test.group
					ToolkitUi.heading(list, group)
				end
				addRow(test.id, test.name)
			end
		end,
	}
end

return TestsPage
