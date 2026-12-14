--[[
	The single main button at the bottom of the screen, with room for a short message.
]]

local UserInputService = game:GetService("UserInputService")

local Elements = require("./Elements")

export type Hud = {
	setVisible: (visible: boolean) -> (),
	setAction: (text: string) -> (),
	setMessage: (text: string) -> (),
}

local Hud = {}

local function keyHint(): string
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "  [Y]"
	elseif preferred == Enum.PreferredInput.KeyboardAndMouse then
		return "  [C]"
	end
	return ""
end

function Hud.new(parent: Instance, onAction: () -> ()): Hud
	local actionText = ""

	local button = Elements.button({
		Name = "MainAction",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(250, 52),
		BackgroundColor3 = Elements.Colors.accent,
		TextColor3 = Elements.Colors.onAccent,
		TextSize = 19,
		Visible = false,
		Parent = parent,
	}, onAction)

	local message = Elements.label({
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -84),
		Size = UDim2.new(1, -40, 0, 24),
		TextStrokeTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
		Parent = parent,
	})

	local function refresh()
		button.Text = actionText .. keyHint()
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)

	return {
		setVisible = function(visible)
			button.Visible = visible
			message.Visible = visible
		end,
		setAction = function(text)
			actionText = text
			refresh()
		end,
		setMessage = function(text)
			message.Text = text
		end,
	}
end

return Hud
