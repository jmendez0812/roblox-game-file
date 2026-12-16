--[[
	Switches for the lines drawn in the world and the readings in the corner of the screen.
]]

local DiagnosticOverlay = require("../DiagnosticOverlay")
local PageKit = require("./PageKit")
local ToolkitUi = require("../ToolkitUi")
local Visualizers = require("../Visualizers")

local VisualsPage = {}

function VisualsPage.build(page: Instance, _panel: PageKit.Panel): PageKit.Page
	ToolkitUi.heading(page, "Readings on screen")
	local overlayRow = ToolkitUi.flow(page)
	for _, group in DiagnosticOverlay.list() do
		ToolkitUi.toggle(overlayRow, group.label, DiagnosticOverlay.isOn(group.id), function(isOn)
			DiagnosticOverlay.set(group.id, isOn)
		end)
	end
	ToolkitUi.text(
		page,
		"These are Roblox's own counters. It gives games no CPU percentage, and no count of what is"
			.. " streamed in, so those are not shown. Press F9 for Roblox's developer console."
	)

	local toggles: { [string]: ToolkitUi.Toggle } = {}
	local rows: { [string]: Frame } = {}
	for _, visual in Visualizers.list() do
		if not rows[visual.group] then
			ToolkitUi.heading(page, visual.group)
			rows[visual.group] = ToolkitUi.flow(page)
		end
		toggles[visual.id] = ToolkitUi.toggle(
			rows[visual.group],
			visual.label,
			false,
			function(isOn)
				Visualizers.set(visual.id, isOn)
			end
		)
	end
	ToolkitUi.text(
		page,
		"Only you see these lines, and they cannot touch anything. Wheel lines need you in the"
			.. " driver's seat. Parts with a curved shape show their box, not their exact hull."
	)
	local function showState()
		for id, toggle in toggles do
			toggle.set(Visualizers.isOn(id))
		end
	end
	ToolkitUi.action(ToolkitUi.flow(page), "Turn all lines off", function()
		Visualizers.clear()
		showState()
	end)
	return { onShown = showState }
end

return VisualsPage
