--[[
	The F4 window: a row of tabs, one page at a time, and a line that says what just happened. Each
	page is built the first time it is opened, and one that fails leaves the others working.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Elements = require("../UI/Elements")
local PageKit = require("./Pages/PageKit")
local ReportsPage = require("./Pages/ReportsPage")
local TabBar = require("../UI/TabBar")
local TeleportPage = require("./Pages/TeleportPage")
local TestsPage = require("./Pages/TestsPage")
local ToolkitUi = require("./ToolkitUi")
local VehiclePage = require("./Pages/VehiclePage")
local VisualsPage = require("./Pages/VisualsPage")
local WorldPage = require("./Pages/WorldPage")

export type DevPanel = { toggle: () -> (), setOpen: (isOpen: boolean) -> () }
type Build = (page: Instance, panel: PageKit.Panel) -> PageKit.Page
type Tab = { id: string, build: Build, frame: ScrollingFrame?, page: PageKit.Page? }

local TAB_HEIGHT = 40
local STATUS_HEIGHT = 24

local DevPanel = {}

function DevPanel.new(parent: ScreenGui, info: Types.ToolkitInfo): DevPanel
	local tabs: { Tab } = {}
	local function add(id: string, build: Build)
		table.insert(tabs, { id = id, build = build, frame = nil, page = nil })
	end
	add("Teleport", TeleportPage.build)
	add("Car", VehiclePage.build)
	if info.hasOverlay then
		add("Visuals and stats", VisualsPage.build)
	end
	add("World", WorldPage.build)
	if info.hasTests then
		add("Tests", TestsPage.build)
	end
	add("Reports", ReportsPage.build)

	local current = tabs[1]
	local openTab: (tab: Tab) -> ()
	local window = ToolkitUi.window(
		"DevPanel",
		`Developer tools, build {info.build}`,
		parent,
		Vector2.new(860, 640),
		function(isOpen)
			if isOpen then
				openTab(current)
			end
		end
	)
	local status = Elements.label({
		Name = "Status",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, STATUS_HEIGHT),
		Text = "",
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = window.body,
	})
	local bar = TabBar.new(window.body, UDim2.new(1, 0, 0, TAB_HEIGHT))
	local holder = Elements.create("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, TAB_HEIGHT + 8),
		Size = UDim2.new(1, 0, 1, -TAB_HEIGHT - STATUS_HEIGHT - 14),
		Parent = window.body,
	})
	local panel: PageKit.Panel = {
		say = function(text, isProblem)
			status.Text = text
			status.TextColor3 = if isProblem then Elements.Colors.danger else Elements.Colors.text
		end,
	}

	local function buildPage(tab: Tab)
		local frame = ToolkitUi.page(tab.id, holder)
		local succeeded, page = pcall(tab.build, frame, panel)
		if not succeeded then
			warn(`[DevTools] The {tab.id} page could not be built: {page}`)
			ToolkitUi.clear(frame)
			ToolkitUi.text(frame, `This page could not be built: {page}`)
		end
		tab.frame = frame
		tab.page = if succeeded then page else nil
	end

	function openTab(tab)
		panel.say("")
		bar.select(tab.id)
		if current.frame then
			current.frame.Visible = false
		end
		current = tab
		if not tab.frame then
			buildPage(tab)
		end
		if tab.frame then
			tab.frame.Visible = true
		end
		if tab.page and tab.page.onShown then
			task.spawn(tab.page.onShown)
		end
	end
	for _, tab in tabs do
		bar.add(tab.id, tab.id, function()
			openTab(tab)
		end)
	end

	return {
		toggle = function()
			window.setOpen(not window.isOpen())
		end,
		setOpen = window.setOpen,
	}
end

return DevPanel
