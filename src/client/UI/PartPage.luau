--[[
	A tab listing every part the vehicle can take in one slot.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elements = require("./Elements")
local Types = require(ReplicatedStorage.Shared.Types)

local PartPage = {}

function PartPage.new(
	parent: Instance,
	slot: string,
	choices: { Types.PartDefinition },
	onPart: (partId: string) -> ()
): Elements.Page
	local strokesByPart: { [string]: any } = {}
	local firstOption: GuiObject? = nil

	-- Tight rows let the next option peek in on a phone, which shows the list scrolls.
	local frame = Elements.page(slot, parent, 5)
	for order, part in choices do
		local button = Elements.button({
			Name = part.id,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, Elements.TOUCH_TARGET),
			Text = part.displayName,
			Parent = frame,
		}, function()
			onPart(part.id)
		end)
		strokesByPart[part.id] = Elements.selectionStroke(button)
		firstOption = firstOption or button
	end

	return {
		frame = frame,
		firstOption = firstOption,
		render = function(build)
			for partId, stroke in strokesByPart do
				stroke.Enabled = partId == build.parts[slot]
			end
		end,
	}
end

return PartPage
