--[[
	A row of tabs that scrolls sideways when it is too narrow for all of them. A faded arrow
	at either end shows that there is more, and pressing it scrolls for players with a mouse.
]]

local Elements = require("./Elements")

local TAB_GAP = 6
local ARROW_WIDTH = 26
-- Kept clear beside a tab scrolled into view, so its neighbour shows past the arrow.
local REVEAL_MARGIN = ARROW_WIDTH + 18
local ARROW_SCROLL_SHARE = 0.6

export type TabBar = {
	add: (name: string, label: string, onActivated: () -> ()) -> (),
	clear: () -> (),
	-- Marks a tab as the open one and scrolls to it.
	select: (name: string) -> (),
}

local TabBar = {}

function TabBar.new(parent: Instance, size: UDim2): TabBar
	local buttons: { [string]: TextButton } = {}
	local lastButton: TextButton? = nil
	local count = 0

	local frame = Elements.create("Frame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		Size = size,
		Parent = parent,
	})
	local row: ScrollingFrame = Elements.create("ScrollingFrame", {
		Name = "Row",
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Parent = frame,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, TAB_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local function maxScroll(): number
		return math.max(row.AbsoluteCanvasSize.X - row.AbsoluteWindowSize.X, 0)
	end

	local function scrollTo(position: number)
		row.CanvasPosition = Vector2.new(math.clamp(position, 0, maxScroll()), 0)
	end

	-- `side` is 0 for the left end and 1 for the right end.
	local function addArrow(name: string, side: number, text: string): GuiObject
		local arrow = Elements.create("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(side, 0),
			AutoButtonColor = false,
			BackgroundColor3 = Elements.Colors.surface,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(side, 0),
			Selectable = false,
			Size = UDim2.new(0, ARROW_WIDTH, 1, 0),
			Text = "",
			Visible = false,
			ZIndex = 2,
			Parent = frame,
		}, {
			Elements.create("UIGradient", {
				Rotation = if side == 0 then 0 else 180,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.5, 0.1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
			Elements.label({
				Name = "Arrow",
				Font = Elements.Fonts.strong,
				Size = UDim2.fromScale(1, 1),
				Text = text,
				TextXAlignment = if side == 0
					then Enum.TextXAlignment.Left
					else Enum.TextXAlignment.Right,
			}),
		})
		arrow.Activated:Connect(function()
			local direction = if side == 0 then -1 else 1
			local step = row.AbsoluteWindowSize.X * ARROW_SCROLL_SHARE
			scrollTo(row.CanvasPosition.X + direction * step)
		end)
		return arrow
	end
	local leftArrow = addArrow("ScrollLeft", 0, "<")
	local rightArrow = addArrow("ScrollRight", 1, ">")

	local function updateArrows()
		leftArrow.Visible = row.CanvasPosition.X > 1
		rightArrow.Visible = row.CanvasPosition.X < maxScroll() - 1
	end
	for _, property in { "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize" } do
		row:GetPropertyChangedSignal(property):Connect(updateArrows)
	end

	local function reveal(button: TextButton)
		local scrolled = row.CanvasPosition.X
		local left = button.AbsolutePosition.X - row.AbsolutePosition.X + scrolled
		local right = left + button.AbsoluteSize.X
		local window = row.AbsoluteWindowSize.X
		if left - REVEAL_MARGIN < scrolled then
			scrollTo(left - REVEAL_MARGIN)
		elseif right + REVEAL_MARGIN > scrolled + window then
			scrollTo(right + REVEAL_MARGIN - window)
		end
	end

	return {
		add = function(name, label, onActivated)
			count += 1
			local button = Elements.button({
				Name = name,
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = count,
				Size = UDim2.fromScale(0, 1),
				Text = label,
				TextSize = 16,
				Parent = row,
			}, onActivated)
			Elements.create("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
				Parent = button,
			})
			button.SelectionGained:Connect(function()
				reveal(button)
			end)
			-- Lets a gamepad step onto tabs that are scrolled out of sight.
			local previous = lastButton
			if previous then
				previous.NextSelectionRight = button
				button.NextSelectionLeft = previous
			end
			lastButton = button
			buttons[name] = button
		end,

		clear = function()
			for _, button in buttons do
				button:Destroy()
			end
			table.clear(buttons)
			lastButton = nil
			count = 0
			row.CanvasPosition = Vector2.zero
		end,

		select = function(name)
			for buttonName, button in buttons do
				local isOpen = buttonName == name
				button.BackgroundColor3 = if isOpen
					then Elements.Colors.accent
					else Elements.Colors.raised
				button.TextColor3 = if isOpen
					then Elements.Colors.onAccent
					else Elements.Colors.text
			end
			reveal(buttons[name])
		end,
	}
end

return TabBar
