--[[
	A label over the player's own car, so they can find it in the lobby.
]]

local Elements = require("./Elements")

export type CarMarker = { show: (model: Model?) -> () }

local HEIGHT = 5

local CarMarker = {}

function CarMarker.new(parent: Instance): CarMarker
	local gui = Elements.create("BillboardGui", {
		Name = "CarMarker",
		AlwaysOnTop = true,
		Enabled = false,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(110, 30),
		StudsOffsetWorldSpace = Vector3.new(0, HEIGHT, 0),
		Parent = parent,
	})
	Elements.label({
		BackgroundColor3 = Elements.Colors.surface,
		BackgroundTransparency = 0.2,
		Font = Elements.Fonts.strong,
		Size = UDim2.fromScale(1, 1),
		Text = "Your car",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	})

	return {
		-- Points at `model`, or hides when it is nil.
		show = function(model)
			gui.Adornee = model and model.PrimaryPart
			gui.Enabled = model ~= nil
		end,
	}
end

return CarMarker
