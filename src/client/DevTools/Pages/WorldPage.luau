--[[
	Doors, time of day and lighting. These change the world for everyone on the server.
]]

local DevClient = require("../DevClient")
local PageKit = require("./PageKit")
local ToolkitUi = require("../ToolkitUi")
local Visualizers = require("../Visualizers")

local DOOR_STATES: { ToolkitUi.Choice } = {
	{ id = "open", label = "Open" },
	{ id = "closed", label = "Closed" },
	{ id = "rest", label = "Normal" },
}
local TIMES = { "Dawn", "Noon", "Afternoon", "Sunset", "Night" }
local PRESETS: { ToolkitUi.Choice } = {
	{ id = "showroom", label = "Showroom" },
	{ id = "night", label = "Night" },
}

local WorldPage = {}

-- "DOR_Lobby_N_TrackExit_02_Curtain" becomes "Lobby N Track Exit 02".
local function doorLabel(name: string): string
	local text = string.gsub(name, "^DOR_", "")
	text = string.gsub(text, "_Curtain$", "")
	text = string.gsub(text, "_", " ")
	return (string.gsub(text, "(%l)(%u)", "%1 %2"))
end

function WorldPage.build(page: Instance, panel: PageKit.Panel): PageKit.Page
	ToolkitUi.text(page, "Everyone on this server sees these changes.")
	ToolkitUi.heading(page, "Doors")
	local state = ToolkitUi.choices(page, DOOR_STATES, "open")
	local doors = ToolkitUi.flow(page)
	local function addDoor(label: string, door: string)
		ToolkitUi.action(doors, label, function()
			local wanted = state.get()
			PageKit.run(panel, `{label}: {wanted}.`, "setDoor", { door = door, state = wanted })
		end)
	end
	addDoor("All doors", "all")

	ToolkitUi.heading(page, "Time of day")
	local times = ToolkitUi.flow(page)
	for _, time in TIMES do
		ToolkitUi.action(times, time, function()
			PageKit.run(panel, `It is {string.lower(time)}.`, "setTime", { time = time })
		end)
	end
	ToolkitUi.heading(page, "Lighting")
	local lighting = ToolkitUi.flow(page)
	for _, preset in PRESETS do
		ToolkitUi.action(lighting, preset.label, function()
			PageKit.run(panel, `{preset.label} lighting.`, "setLighting", { preset = preset.id })
		end)
	end
	ToolkitUi.heading(page, "Prompts")
	local prompts = ToolkitUi.toggle(
		ToolkitUi.flow(page),
		"Show prompt distances",
		false,
		function(isOn)
			Visualizers.set("prompts", isOn)
		end
	)
	ToolkitUi.heading(page, "Undo")
	ToolkitUi.action(ToolkitUi.flow(page), "Reset doors and lighting", function()
		PageKit.run(panel, "Doors, time and lighting are back to normal.", "resetEnvironment")
	end)

	local isLoaded = false
	return {
		onShown = function()
			prompts.set(Visualizers.isOn("prompts"))
			if isLoaded then
				return
			end
			local result = DevClient.call("doors")
			if not result.ok then
				panel.say(DevClient.explain(result.error), true)
				return
			end
			isLoaded = true
			for _, name in result.value do
				addDoor(doorLabel(name), name)
			end
		end,
	}
end

return WorldPage
