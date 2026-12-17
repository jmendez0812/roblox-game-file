--[[
	Presses the interface's buttons. Scripts cannot click, so this remembers what every button does
	when Elements makes it, and runs that. It checks first that a player could have pressed it.

	This proves that a button exists, shows and works. It does not prove that a finger can reach it.
]]

local Players = game:GetService("Players")

local client = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client") :: any
local Elements = (require)(client:WaitForChild("UI"):WaitForChild("Elements")) :: any

-- Not a weak table: Luau would forget a button that is on screen but that no script holds.
local handlers: { [GuiButton]: () -> () } = {}

local Buttons = {}

function Buttons.watch()
	local make = Elements.button
	Elements.button = function(properties: any, onActivated: () -> ())
		local button = make(properties, onActivated)
		handlers[button] = onActivated
		button.Destroying:Connect(function()
			handlers[button] = nil
		end)
		return button
	end
end

function Buttons.isShown(item: GuiObject): boolean
	local current: Instance? = item
	while current and not current:IsA("ScreenGui") do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	local hasSize = item.AbsoluteSize.X > 4 and item.AbsoluteSize.Y > 4
	return current ~= nil and (current :: ScreenGui).Enabled and hasSize
end

-- The shown button with this name under `parent`, waiting for it for a moment.
function Buttons.find(parent: Instance, name: string, seconds: number?): GuiButton?
	local deadline = os.clock() + (seconds or 3)
	repeat
		for _, item in parent:GetDescendants() do
			if item:IsA("GuiButton") and item.Name == name and Buttons.isShown(item) then
				return item
			end
		end
		task.wait()
	until os.clock() > deadline
	return nil
end

-- Presses it and waits until what it does is finished.
function Buttons.press(parent: Instance, name: string, seconds: number?)
	local button = Buttons.find(parent, name, seconds)
	assert(button, `there is no button called "{name}" on screen`)
	local handler = handlers[button]
	assert(handler, `the button "{name}" does nothing`)
	handler()
end

return Buttons
