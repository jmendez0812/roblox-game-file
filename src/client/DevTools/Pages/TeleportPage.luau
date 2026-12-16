--[[
	Moves the developer, or their car with them in it, to a known place or to typed coordinates.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)
local DevClient = require("../DevClient")
local PageKit = require("./PageKit")
local Telemetry = require("../Telemetry")
local ToolkitUi = require("../ToolkitUi")

local TeleportPage = {}

function TeleportPage.build(page: Instance, panel: PageKit.Panel): PageKit.Page
	local withCar, keepSpeed = false, false
	local options = ToolkitUi.flow(page)
	ToolkitUi.toggle(options, "Take my car", false, function(isOn)
		withCar = isOn
	end)
	ToolkitUi.toggle(options, "Keep its speed", false, function(isOn)
		keepSpeed = isOn
	end)

	local function go(label: string, target: { [string]: any })
		target.withCar = withCar
		target.keepSpeed = keepSpeed
		PageKit.run(panel, `Now at {label}.`, "teleport", target)
	end

	local places = ToolkitUi.group(page)
	ToolkitUi.heading(page, "Coordinates")
	local input = ToolkitUi.input(page, "/teleport x y z", ToolkitUi.ROW_HEIGHT)
	local row = ToolkitUi.flow(page)
	local here = ToolkitUi.copyable(page, "")
	ToolkitUi.action(row, "Go", function()
		local at = PlaceRules.parse(input.Text)
		if at then
			go("those coordinates", { x = at.x, y = at.y, z = at.z })
		else
			panel.say(DevClient.explain("InvalidPlace"), true)
		end
	end)
	ToolkitUi.action(row, "Where am I?", function()
		local position = Telemetry.frame().Position
		here.Text = PlaceRules.toCommand(position.X, position.Y, position.Z)
		here:CaptureFocus()
	end)

	local isLoaded = false
	return {
		onShown = function()
			if isLoaded then
				return
			end
			local result = DevClient.call("places")
			if not result.ok then
				panel.say(DevClient.explain(result.error), true)
				return
			end
			isLoaded = true
			local rows: { [string]: Frame } = {}
			for _, place in result.value do
				if not rows[place.group] then
					ToolkitUi.heading(places, place.group)
					rows[place.group] = ToolkitUi.flow(places)
				end
				local label = if place.allowsCar then place.label else `{place.label} (on foot)`
				ToolkitUi.action(rows[place.group], label, function()
					go(place.label, { place = place.id })
				end)
			end
		end,
	}
end

return TeleportPage
