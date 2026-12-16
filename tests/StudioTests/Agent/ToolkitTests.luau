--[[
	Uses the developer panel and the bug reporter the way a person does: opens them with their own
	buttons, presses what is inside, and reads what they say.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Buttons = require("./Buttons")
local Car = require("./Car")

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui") :: any
local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client") :: any

local TABS = { "Teleport", "Car", "Visuals and stats", "World", "Tests", "Reports" }

local ToolkitTests = {}

local function window(name: string): any
	return gui:WaitForChild("Toolkit"):FindFirstChild(name)
end

local function open(button: string, name: string): any
	local found = window(name)
	if not found.Visible then
		Buttons.press(gui.ToolkitButtons, button)
	end
	return found
end

local function close(name: string)
	local found = window(name)
	if found and found.Visible then
		Buttons.press(found, "Close")
	end
end

-- Everything written under `parent` right now, joined.
local function read(parent: Instance): string
	local lines = {}
	for _, item in parent:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextBox")) and Buttons.isShown(item) then
			table.insert(lines, (item :: any).Text)
		end
	end
	return table.concat(lines, "\n")
end

local function box(parent: Instance, start: string): TextBox
	for _, item in parent:GetDescendants() do
		if item:IsA("TextBox") and string.sub(item.Name, 1, #start) == start then
			return item
		end
	end
	error(`there is no text box called "{start}"`)
end

local function status(panel: any): string
	return panel.Body.Status.Text
end

local function positionOf(): Vector3
	return (player.Character :: any):GetPivot().Position
end

-- Every page opens and has something on it.
function ToolkitTests.pages(test: any)
	local panel = open("Dev", "DevPanel")
	test.need(panel.Visible, "the Dev button opens the panel")
	for _, tab in TABS do
		Buttons.press(panel.Body.Tabs, tab)
		task.wait(0.6)
		local page = panel.Body.Pages:FindFirstChild(tab)
		test.need(page ~= nil and page.Visible, `{tab} opens`)
		test.check(not string.find(read(page), "could not be built"), `{tab} is built`)
		local buttons = 0
		for _, item in page:GetDescendants() do
			buttons += if item:IsA("GuiButton") then 1 else 0
		end
		test.check(buttons > 3, `{tab} has {buttons} buttons`)
	end
	local view = (Workspace.CurrentCamera :: Camera).ViewportSize
	local size = panel.AbsoluteSize
	test.check(
		size.X <= view.X and size.Y <= view.Y,
		`the panel fits the screen: {size.X} x {size.Y} in {view.X} x {view.Y}`
	)
	close("DevPanel")
	test.check(not panel.Visible, "the X closes it")
end

function ToolkitTests.teleport(test: any)
	local panel = open("Dev", "DevPanel")
	Buttons.press(panel.Body.Tabs, "Teleport")
	local page = panel.Body.Pages.Teleport
	local before = positionOf()
	Buttons.press(page, "Track Gate", 5)
	task.wait(0.5)
	test.check((positionOf() - before).Magnitude > 20, `a place moves the player: {status(panel)}`)

	local input = box(page, "/teleport")
	input.Text = "/teleport 400 3 0"
	Buttons.press(page, "Go")
	task.wait(0.5)
	local at = positionOf()
	test.check(math.abs(at.X - 400) < 5 and math.abs(at.Z) < 5, `typed coordinates work: {at}`)
	input.Text = "nowhere"
	Buttons.press(page, "Go")
	test.check(string.find(status(panel), "three numbers") ~= nil, "bad coordinates are explained")
	input.Text = ""
	Buttons.press(page, "Where am I?")
	local here = box(page, "Copyable")
	test.check(string.find(here.Text, "^/teleport %d+") ~= nil, `it shows "{here.Text}"`)
	close("DevPanel")
end

-- Spawning, swapping and tuning a car from the panel. { first, second: { id, name } }
function ToolkitTests.car(test: any, options: any)
	local panel = open("Dev", "DevPanel")
	Buttons.press(panel.Body.Tabs, "Car")
	local page = panel.Body.Pages.Car
	task.wait(0.5)
	Buttons.press(page, options.first.name)
	Buttons.press(page, "Garage bay")
	Buttons.press(page, "Spawn")
	test.need(Car.waitFor(options.first.id), `{options.first.name} comes out: {status(panel)}`)
	local firstModel = Car.model
	Buttons.press(page, options.second.name)
	Buttons.press(page, "Swap where it stands")
	test.need(Car.waitFor(options.second.id), `it becomes {options.second.name}: {status(panel)}`)
	test.check(firstModel.Parent == nil, "the first car is gone")

	local slider = page:FindFirstChild("Top speed", true)
	for _ = 1, 14 do
		Buttons.press(slider, "+")
		task.wait(0.1)
	end
	local value = Car.model:GetAttribute("DevTuning_topSpeed")
	test.check(value == 1.5, `the slider stops at its limit: {value}`)
	Buttons.press(page, "Reset to Default")
	task.wait(0.3)
	value = Car.model:GetAttribute("DevTuning_topSpeed")
	test.check(value == nil, `Reset to Default clears it: {value}`)
	local model = Car.model
	Buttons.press(page, "Despawn")
	task.wait(0.3)
	test.check(model.Parent == nil, `Despawn removes it: {status(panel)}`)
	close("DevPanel")
end

-- Doors, time and lighting from the panel, and their undo.
function ToolkitTests.world(test: any)
	local clock, brightness = Lighting.ClockTime, Lighting.Brightness
	local panel = open("Dev", "DevPanel")
	Buttons.press(panel.Body.Tabs, "World")
	local page = panel.Body.Pages.World
	for _, name in { "Dawn", "Noon", "Sunset" } do
		Buttons.press(page, name)
		task.wait(0.3)
	end
	test.check(Lighting.ClockTime ~= clock, `the time changes: {Lighting.ClockTime}`)
	Buttons.press(page, "Closed")
	Buttons.press(page, "Lobby N Track Exit 02", 5)
	test.check(string.find(status(panel), "closed") ~= nil, `one door closes: {status(panel)}`)
	task.wait(1.2)
	Buttons.press(page, "Reset doors and lighting")
	task.wait(1.2)
	test.check(
		math.abs(Lighting.ClockTime - clock) < 0.01
			and math.abs(Lighting.Brightness - brightness) < 0.01,
		`undo restores the light: {clock}, {brightness} and now {Lighting.ClockTime}, `
			.. `{Lighting.Brightness}`
	)
	close("DevPanel")
end

local function countAll(className: string): number
	local count = 0
	for _, place in { Workspace :: Instance, gui } do
		for _, item in place:GetDescendants() do
			count += if item:IsA(className) then 1 else 0
		end
	end
	return count
end

-- Every visual draws without an error, adds nothing solid, and leaves nothing behind.
function ToolkitTests.visuals(test: any)
	local Visualizers = (require)(client.DevTools.Visualizers) :: any
	local parts, idle = countAll("BasePart"), countAll("WireframeHandleAdornment")
	for _, visual in Visualizers.list() do
		Visualizers.set(visual.id, true)
		Car.press({ Throttle = 0.4 })
		task.wait(0.4)
		test.check(Visualizers.isOn(visual.id), `{visual.label} turns on`)
	end
	task.wait(0.6)
	local shown = countAll("WireframeHandleAdornment")
	test.check(shown > idle, `lines are drawn by {shown - idle} adornments`)
	test.check(countAll("BasePart") == parts, `no parts were added to the {parts}`)
	Visualizers.clear()
	Car.press({})
	task.wait(0.2)
	test.check(countAll("WireframeHandleAdornment") == idle, "nothing is left when they are off")
end

-- Every reading of the overlay has a value while driving.
function ToolkitTests.overlay(test: any)
	local DiagnosticOverlay = (require)(client.DevTools.DiagnosticOverlay) :: any
	local before: { [Instance]: boolean } = {}
	for _, item in gui:GetChildren() do
		before[item] = true
	end
	for _, group in DiagnosticOverlay.list() do
		DiagnosticOverlay.set(group.id, true)
	end
	task.wait(2)
	local screen: Instance? = nil
	for _, item in gui:GetChildren() do
		if not before[item] then
			screen = item
		end
	end
	test.need(screen ~= nil, "the overlay is on screen")
	local filled, empty = 0, {}
	for _, label in (screen :: Instance):GetDescendants() do
		if label:IsA("TextLabel") and label.Position.X.Scale > 0.4 then
			if label.Text == "-" or label.Text == "" then
				table.insert(empty, (label.Parent :: Instance).Name)
			else
				filled += 1
			end
		end
	end
	test.check(filled > 10, `{filled} readings have a value`)
	test.check(#empty == 0, `readings without a value: {table.concat(empty, ", ")}`)
	for _, group in DiagnosticOverlay.list() do
		DiagnosticOverlay.set(group.id, false)
	end
	task.wait(0.2)
	test.check((screen :: Instance).Parent == nil, "it is gone when every group is off")
end

-- Fills in the reporter and sends it. { words }
function ToolkitTests.report(test: any, options: any)
	local ReportRules = (require)(ReplicatedStorage.Shared.DevTools.ReportRules) :: any
	local form = open("Report Bug", "ReportBug")
	test.need(form.Visible, "the Report Bug button opens the form")
	Buttons.press(form, "Send report")
	test.check(string.find(read(form), "Choose what it is about") ~= nil, "it asks for a topic")
	Buttons.press(form, ReportRules.CATEGORIES[1].label)
	Buttons.press(form, ReportRules.SEVERITIES[2].label)
	Buttons.press(form, "Send report")
	test.check(string.find(read(form), "Describe what happened") ~= nil, "it asks what happened")
	box(form, "Describe").Text = options.words
	Buttons.press(form, "Send report")
	local text = read(form)
	test.check(string.find(text, "Thank you") ~= nil, "it says thank you")
	local id = string.match(text, "R%d%d%d%d%d%d%-%d+%-%w+")
	test.check(id ~= nil, `it shows the report's number: {id}`)
	test.check(string.find(text, "/teleport %-?%d") ~= nil, "it shows the coordinates")
	close("ReportBug")
end

-- Finds the report in the panel, reads it and marks it as fixed. { words }
function ToolkitTests.review(test: any, options: any)
	local panel = open("Dev", "DevPanel")
	Buttons.press(panel.Body.Tabs, "Reports")
	local page = panel.Body.Pages.Reports
	Buttons.press(page, "Refresh")
	task.wait(0.3)
	local found: TextButton? = nil
	for _, item in page:GetDescendants() do
		if item:IsA("TextButton") and string.find(item.Text, options.words, 1, true) then
			found = item
		end
	end
	test.need(found ~= nil, "the report is in the list")
	Buttons.press(page, (found :: TextButton).Name)
	task.wait(0.3)
	local text = read(page)
	for _, words in { "Where:", "/teleport", "Server", "The seconds before", "fps" } do
		test.check(string.find(text, words, 1, true) ~= nil, `the report shows "{words}"`)
	end
	Buttons.press(page, "Fixed")
	test.check(string.find(status(panel), "Fixed") ~= nil, `its status changes: {status(panel)}`)
	Buttons.press(page, "Go there")
	local isThere = string.find(status(panel), "You are where") ~= nil
	test.check(isThere, `it takes the developer there: {status(panel)}`)
	Buttons.press(page, "Back to the list")
	close("DevPanel")
end

-- Which of the toolkit's buttons exist. { dev, feedback }
function ToolkitTests.buttons(test: any, options: any)
	task.wait(3)
	local row = gui:FindFirstChild("ToolkitButtons")
	for name, isWanted in { Dev = options.dev, ["Report Bug"] = options.feedback } do
		local isThere = row ~= nil and row:FindFirstChild(name, true) ~= nil
		test.check(
			isThere == isWanted,
			`the {name} button is {if isThere then "there" else "missing"}`
		)
	end
end

return ToolkitTests
