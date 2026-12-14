--[[
	A tab listing named choices, one of which is selected: the parts for one slot, or the
	suspension presets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elements = require("./Elements")
local Types = require(ReplicatedStorage.Shared.Types)

export type Option = { id: string, displayName: string }

local OptionPage = {}

function OptionPage.new(
	parent: Instance,
	name: string,
	options: { Option },
	getSelected: (build: Types.VehicleBuild) -> string,
	onOption: (id: string) -> ()
): Elements.Page
	local strokes: { [string]: any } = {}
	local firstOption: GuiObject? = nil

	-- Tight rows let the next option peek in on a phone, which shows the list scrolls.
	local frame = Elements.page(name, parent, 5)
	for order, option in options do
		local button = Elements.button({
			Name = option.id,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, Elements.TOUCH_TARGET),
			Text = option.displayName,
			Parent = frame,
		}, function()
			onOption(option.id)
		end)
		strokes[option.id] = Elements.selectionStroke(button)
		firstOption = firstOption or button
	end

	return {
		frame = frame,
		firstOption = firstOption,
		render = function(build)
			local selected = getSelected(build)
			for id, stroke in strokes do
				stroke.Enabled = id == selected
			end
		end,
	}
end

return OptionPage
