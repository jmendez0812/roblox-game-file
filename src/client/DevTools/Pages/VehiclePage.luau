--[[
	Brings out, swaps, rights and tunes the developer's own car.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevToolsConfig = require(ReplicatedStorage.Shared.Config.DevToolsConfig)
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)
local DevClient = require("../DevClient")
local PageKit = require("./PageKit")
local ToolkitUi = require("../ToolkitUi")

local STEP = 0.05
local BAY = "bay"
local SPAWN_PLACES: { ToolkitUi.Choice } = {
	{ id = BAY, label = "Garage bay" },
	{ id = "player", label = "Where I stand" },
	{ id = "garage.scissorlift", label = "Scissor lift" },
	{ id = "track.StartFinish", label = "Start line" },
	{ id = "track.Slalom", label = "Slalom" },
	{ id = "track.Ramp", label = "Ramp" },
}

local VehiclePage = {}

function VehiclePage.build(page: Instance, panel: PageKit.Panel): PageKit.Page
	local cars: { ToolkitUi.Choice } = {}
	for id, definition in VehicleConfig do
		table.insert(cars, { id = id, label = definition.displayName })
	end
	table.sort(cars, function(a, b)
		return a.label < b.label
	end)

	local sliders: { [string]: ToolkitUi.Slider } = {}
	local function showTuning()
		local result = DevClient.call("readTuning")
		if result.ok then
			for key, slider in sliders do
				slider.set(result.value[key] or 1)
			end
		end
	end
	local function button(
		row: Instance,
		text: string,
		done: string,
		command: string,
		argument: (() -> { [string]: any })?
	)
		ToolkitUi.action(row, text, function()
			PageKit.run(panel, done, command, if argument then argument() else nil)
			-- A different car has its own tuning.
			showTuning()
		end)
	end

	ToolkitUi.heading(page, "Car")
	local car = ToolkitUi.choices(page, cars, cars[1].id)
	ToolkitUi.heading(page, "Where")
	local place = ToolkitUi.choices(page, SPAWN_PLACES, BAY)
	local row = ToolkitUi.flow(page)
	button(row, "Spawn", "The car is out.", "spawnCar", function()
		local where = place.get()
		return { vehicle = car.get(), place = if where == BAY then nil else where }
	end)
	button(row, "Swap where it stands", "Swapped.", "swapCar", function()
		return { vehicle = car.get() }
	end)
	button(row, "Despawn", "The car is gone.", "despawnCar")

	ToolkitUi.heading(page, "Put it right")
	row = ToolkitUi.flow(page)
	button(row, "Unflip", "Back on its wheels.", "unflipCar")
	button(row, "To recovery area", "In the recovery area.", "unflipCar", function()
		return { toRecovery = true }
	end)
	button(row, "Repair", "A fresh copy with the same build.", "repairCar")
	button(row, "Factory build", "Paint, parts and stance are standard.", "resetBuild")

	ToolkitUi.heading(page, "Live tuning")
	ToolkitUi.text(
		page,
		"Only for this car on this server, until you reset it or bring out another. Nothing is saved,"
			.. " and HandlingConfig does not change. Roblox cannot reload config files while playing:"
			.. " start a new play session for that."
	)
	for _, tunable in DevToolsConfig.tunables do
		sliders[tunable.key] = ToolkitUi.slider(
			page,
			tunable.label,
			{ min = tunable.min, max = tunable.max, step = STEP },
			1,
			function(value)
				local text = string.format("%s is %.2fx.", tunable.label, value)
				PageKit.run(panel, text, "tune", { key = tunable.key, value = value })
			end
		)
	end
	button(ToolkitUi.flow(page), "Reset to Default", "All tuning is back to normal.", "resetTuning")

	return { onShown = showTuning }
end

return VehiclePage
