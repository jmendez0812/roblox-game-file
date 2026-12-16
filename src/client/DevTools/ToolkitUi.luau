--[[
	Building blocks for the developer panel and the bug reporter: dark glass windows that fit phones,
	and controls that work with a mouse, a finger or a gamepad. Colors and fonts come from Elements.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Elements = require("../UI/Elements")

export type Window = {
	frame: Frame,
	-- Everything below the title.
	body: Frame,
	isOpen: () -> boolean,
	setOpen: (isOpen: boolean) -> (),
}
export type Choice = { id: string, label: string }
export type Choices = { get: () -> string?, set: (id: string?) -> () }
export type Toggle = { set: (isOn: boolean) -> () }
export type Slider = { set: (value: number) -> () }
export type Readings = { set: (name: string, text: string) -> () }

local Colors, Fonts = Elements.Colors, Elements.Fonts
local GLASS = 0.12
local ROW_HEIGHT = 40
local TITLE_HEIGHT = 48
local GAP = 8
-- Above the game's own actions, so B closes the window and nothing else.
local PRIORITY = Enum.ContextActionPriority.High.Value + 1

local ToolkitUi = {}

ToolkitUi.ROW_HEIGHT = ROW_HEIGHT

-- Children appear in the order they are made.
local function nextOrder(parent: Instance): number
	return #parent:GetChildren() + 1
end

local function column(gap: number): Instance
	return Elements.create("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

function ToolkitUi.screen(name: string, order: number): ScreenGui
	return Elements.create("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
end

-- A see-through panel with a light edge.
function ToolkitUi.glass(name: string, parent: Instance): Frame
	return Elements.create("Frame", {
		Name = name,
		Active = true,
		BackgroundColor3 = Colors.surface,
		BackgroundTransparency = GLASS,
		BorderSizePixel = 0,
		Parent = parent,
	}, {
		Elements.corner(14),
		Elements.create("UIStroke", {
			Color = Colors.text,
			Transparency = 0.82,
		}),
		Elements.create("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 200, 214)),
			Rotation = 90,
		}),
	})
end

-- A centered window that shrinks to fit the screen. `onToggled` runs after it opens or closes.
function ToolkitUi.window(
	name: string,
	title: string,
	parent: Instance,
	size: Vector2,
	onToggled: (isOpen: boolean) -> ()
): Window
	local frame = ToolkitUi.glass(name, parent)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(1, -16, 1, -12)
	frame.Visible = false
	Elements.create("UISizeConstraint", { MaxSize = size, Parent = frame })
	Elements.label({
		Name = "Title",
		Font = Fonts.strong,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -80, 0, TITLE_HEIGHT),
		Text = title,
		TextSize = 20,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	local body = Elements.create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, TITLE_HEIGHT),
		Size = UDim2.new(1, -24, 1, -TITLE_HEIGHT - 10),
		Parent = frame,
	})

	local action = `Close{name}`
	local isOpen = false
	local window: Window
	local closeButton = Elements.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 3),
		Size = UDim2.fromOffset(Elements.TOUCH_TARGET, TITLE_HEIGHT - 6),
		Text = "X",
		Parent = frame,
	}, function()
		window.setOpen(false)
	end)

	window = {
		frame = frame,
		body = body,
		isOpen = function()
			return isOpen
		end,
		setOpen = function(wanted)
			if wanted == isOpen then
				return
			end
			isOpen = wanted
			frame.Visible = wanted
			if wanted then
				ContextActionService:BindActionAtPriority(action, function(_, state)
					if state == Enum.UserInputState.Begin then
						window.setOpen(false)
					end
					return Enum.ContextActionResult.Sink
				end, false, PRIORITY, Enum.KeyCode.ButtonB)
				if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
					GuiService.SelectedObject = closeButton
				end
			else
				ContextActionService:UnbindAction(action)
				local selected = GuiService.SelectedObject
				if selected and selected:IsDescendantOf(frame) then
					GuiService.SelectedObject = nil
				end
			end
			onToggled(wanted)
		end,
	}
	return window
end

-- A page that scrolls when its content is too tall.
function ToolkitUi.page(name: string, parent: Instance): ScrollingFrame
	return Elements.create("ScrollingFrame", {
		Name = name,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		ScrollBarImageColor3 = Colors.mutedText,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	}, {
		column(GAP),
		Elements.create("UIPadding", {
			PaddingBottom = UDim.new(0, 16),
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 4),
		}),
	})
end

-- A group of things stacked inside a page, which can be hidden as one.
function ToolkitUi.group(parent: Instance): Frame
	return Elements.create("Frame", {
		Name = "Group",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(parent),
		Size = UDim2.fromScale(1, 0),
		Parent = parent,
	}, { column(GAP) })
end

function ToolkitUi.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function ToolkitUi.heading(parent: Instance, text: string): TextLabel
	return Elements.label({
		Name = "Heading",
		Font = Fonts.strong,
		LayoutOrder = nextOrder(parent),
		Size = UDim2.new(1, 0, 0, 26),
		Text = text,
		TextColor3 = Colors.accent,
		TextSize = 17,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Parent = parent,
	})
end

-- Wrapped text that takes as much height as it needs.
function ToolkitUi.text(parent: Instance, text: string, color: Color3?): TextLabel
	return Elements.label({
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = nextOrder(parent),
		Size = UDim2.fromScale(1, 0),
		Text = text,
		TextColor3 = color or Colors.mutedText,
		TextSize = 15,
		TextWrapped = true,
		Parent = parent,
	})
end

-- A row of buttons that continues on the next line when it is full.
function ToolkitUi.flow(parent: Instance): Frame
	return Elements.create("Frame", {
		Name = "Flow",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(parent),
		Size = UDim2.fromScale(1, 0),
		Parent = parent,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Wraps = true,
		}),
	})
end

function ToolkitUi.action(parent: Instance, text: string, onActivated: () -> ()): TextButton
	return Elements.create("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		Parent = Elements.button({
			Name = text,
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = nextOrder(parent),
			Size = UDim2.fromOffset(0, ROW_HEIGHT),
			Text = text,
			TextSize = 15,
			Parent = parent,
		}, onActivated),
	}).Parent
end

local function paintChosen(button: TextButton, isChosen: boolean)
	button.BackgroundColor3 = if isChosen then Colors.accent else Colors.raised
	button.TextColor3 = if isChosen then Colors.onAccent else Colors.text
end

function ToolkitUi.toggle(
	parent: Instance,
	text: string,
	isOn: boolean,
	onChanged: (isOn: boolean) -> ()
): Toggle
	local button: TextButton
	button = ToolkitUi.action(parent, text, function()
		isOn = not isOn
		paintChosen(button, isOn)
		onChanged(isOn)
	end)
	paintChosen(button, isOn)
	return {
		set = function(value)
			isOn = value
			paintChosen(button, value)
		end,
	}
end

-- Pills of which at most one is chosen.
function ToolkitUi.choices(
	parent: Instance,
	list: { Choice },
	chosen: string?,
	onChanged: ((id: string) -> ())?
): Choices
	local row = ToolkitUi.flow(parent)
	local buttons: { [string]: TextButton } = {}
	local function set(id: string?)
		chosen = id
		for name, button in buttons do
			paintChosen(button, name == id)
		end
	end
	for _, choice in list do
		buttons[choice.id] = ToolkitUi.action(row, choice.label, function()
			set(choice.id)
			if onChanged then
				onChanged(choice.id)
			end
		end)
	end
	set(chosen)
	return {
		get = function()
			return chosen
		end,
		set = set,
	}
end

-- A bar to drag, with buttons at both ends for small steps and for gamepads. `onChanged` runs when
-- the value settles, not on every pixel of a drag.
function ToolkitUi.slider(
	parent: Instance,
	text: string,
	range: { min: number, max: number, step: number },
	value: number,
	onChanged: (value: number) -> ()
): Slider
	local holder = Elements.create("Frame", {
		Name = text,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(parent),
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT + 22),
		Parent = parent,
	})
	local caption = Elements.label({
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 15,
		Parent = holder,
	})
	local bar = Elements.create("TextButton", {
		Name = "Bar",
		AutoButtonColor = false,
		BackgroundColor3 = Colors.raised,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(ROW_HEIGHT + GAP, 22 + ROW_HEIGHT / 2 - 8),
		Selectable = false,
		Size = UDim2.new(1, -(ROW_HEIGHT + GAP) * 2, 0, 16),
		Text = "",
		Parent = holder,
	}, { Elements.corner(8) })
	local fill = Elements.create("Frame", {
		Name = "Fill",
		BackgroundColor3 = Colors.accent,
		BorderSizePixel = 0,
		Parent = bar,
	}, { Elements.corner(8) })

	local function show()
		local share = (value - range.min) / (range.max - range.min)
		fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		caption.Text = string.format("%s: %.2fx", text, value)
	end
	local function setTo(wanted: number)
		value = math.clamp(math.round(wanted / range.step) * range.step, range.min, range.max)
		show()
	end
	for side, label in { [0] = "-", [1] = "+" } do
		Elements.button({
			Name = label,
			AnchorPoint = Vector2.new(side, 0),
			Position = UDim2.new(side, 0, 0, 22),
			Size = UDim2.fromOffset(ROW_HEIGHT, ROW_HEIGHT),
			Text = label,
			Parent = holder,
		}, function()
			setTo(value + range.step * (side * 2 - 1))
			onChanged(value)
		end)
	end

	local function followPointer(input: InputObject)
		local share = (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X
		setTo(range.min + (range.max - range.min) * math.clamp(share, 0, 1))
	end
	bar.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		followPointer(input)
		local moved: RBXScriptConnection, ended: RBXScriptConnection
		moved = UserInputService.InputChanged:Connect(function(change: InputObject)
			if change == input or change.UserInputType == Enum.UserInputType.MouseMovement then
				followPointer(change)
			end
		end)
		ended = UserInputService.InputEnded:Connect(function(finished: InputObject)
			if finished == input or finished.UserInputType == kind then
				moved:Disconnect()
				ended:Disconnect()
				onChanged(value)
			end
		end)
	end)
	show()
	return {
		set = function(wanted)
			setTo(wanted)
		end,
	}
end

function ToolkitUi.input(parent: Instance, hint: string, height: number): TextBox
	local isTall = height > ROW_HEIGHT
	return Elements.create("TextBox", {
		Name = hint,
		BackgroundColor3 = Colors.raised,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Font = Fonts.body,
		LayoutOrder = nextOrder(parent),
		MultiLine = isTall,
		PlaceholderColor3 = Colors.mutedText,
		PlaceholderText = hint,
		Size = UDim2.new(1, 0, 0, height),
		Text = "",
		TextColor3 = Colors.text,
		TextSize = 16,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = if isTall then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
		Parent = parent,
	}, { Elements.corner(8), Elements.padding(10) })
end

-- Text that selects itself when pressed. Roblox lets scripts select text but not fill the
-- clipboard, so copying still takes Ctrl+C, or Copy on a phone.
function ToolkitUi.copyable(parent: Instance, text: string): TextBox
	local box = ToolkitUi.input(parent, "", ROW_HEIGHT)
	box.Name = "Copyable"
	box.Text = text
	box.TextEditable = false
	box.Focused:Connect(function()
		-- Pressing the box moves the cursor after this event, which would undo the selection.
		task.defer(function()
			box.SelectionStart = 1
			box.CursorPosition = #box.Text + 1
		end)
	end)
	return box
end

-- Two columns of names and values, updated by name.
function ToolkitUi.readings(parent: Instance, names: { string }, textSize: number?): Readings
	local size = textSize or 15
	local values: { [string]: TextLabel } = {}
	local shown: { [string]: string } = {}
	for _, name in names do
		local row = Elements.create("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(parent),
			Size = UDim2.new(1, 0, 0, size + 4),
			Parent = parent,
		})
		Elements.label({
			Size = UDim2.fromScale(0.46, 1),
			Text = name,
			TextColor3 = Colors.mutedText,
			TextSize = size,
			Parent = row,
		})
		values[name] = Elements.label({
			Position = UDim2.fromScale(0.46, 0),
			Size = UDim2.fromScale(0.54, 1),
			Text = "-",
			TextSize = size,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
	end
	return {
		set = function(name, text)
			if shown[name] ~= text then
				shown[name] = text
				values[name].Text = text
			end
		end,
	}
end

return ToolkitUi
