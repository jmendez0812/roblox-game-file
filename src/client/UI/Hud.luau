--[[
	The main button at the bottom of the screen, one above it that picks a car, and room for a short
	message.
]]

local UserInputService = game:GetService("UserInputService")

local Elements = require("./Elements")

export type Hud = {
	setVisible: (visible: boolean) -> (),
	setAction: (text: string) -> (),
	getAction: () -> string,
	-- The car that is picked, or nil when there is only one to pick.
	setCar: (name: string?) -> (),
	setMessage: (text: string) -> (),
	-- Removes the message if it is still this one.
	clearMessage: (text: string) -> (),
}

local Hud = {}

local function keyHint(key: string, gamepad: string): string
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return `  [{gamepad}]`
	elseif preferred == Enum.PreferredInput.KeyboardAndMouse then
		return `  [{key}]`
	end
	return ""
end

function Hud.new(parent: Instance, onAction: () -> (), onNextCar: () -> ()): Hud
	local actionText = ""
	local carName: string? = nil
	local isVisible = false

	local button = Elements.button({
		Name = "MainAction",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -86),
		Size = UDim2.fromOffset(250, 52),
		BackgroundColor3 = Elements.Colors.accent,
		TextColor3 = Elements.Colors.onAccent,
		TextSize = 19,
		Visible = false,
		Parent = parent,
	}, onAction)

	local carButton = Elements.button({
		Name = "NextCar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -145),
		Size = UDim2.fromOffset(250, Elements.TOUCH_TARGET),
		TextSize = 16,
		Visible = false,
		Parent = parent,
	}, onNextCar)

	local message = Elements.label({
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -194),
		Size = UDim2.new(1, -40, 0, 24),
		TextStrokeTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
		Parent = parent,
	})

	local function refresh()
		button.Text = actionText .. keyHint("C", "Y")
		carButton.Text = `Car: {carName or ""} >{keyHint("G", "D-pad right")}`
		carButton.Visible = isVisible and carName ~= nil
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)

	return {
		setVisible = function(visible)
			button.Visible = visible
			message.Visible = visible
			isVisible = visible
			refresh()
		end,
		getAction = function()
			return actionText
		end,
		setAction = function(text)
			actionText = text
			refresh()
		end,
		setCar = function(name)
			carName = name
			refresh()
		end,
		setMessage = function(text)
			message.Text = text
		end,
		clearMessage = function(text)
			if message.Text == text then
				message.Text = ""
			end
		end,
	}
end

return Hud
