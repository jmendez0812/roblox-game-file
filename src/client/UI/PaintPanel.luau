--[[
	The paint panel: color swatches, finish choice, reset and confirm.

	It only displays the state given to `render` and reports what the player pressed. On
	wide screens it docks to the right; on tall screens it becomes a sheet at the bottom.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local Elements = require("./Elements")

local MARGIN = 12
local PADDING = 14
local HEADER_HEIGHT = 44
local FOOTER_HEIGHT = 76
local TALL_SHEET_SHARE = 0.46

export type State = {
	title: string,
	paint: Types.Paint,
	isChanged: boolean,
	isPending: boolean,
	message: string,
	isError: boolean,
}

export type Callbacks = {
	onColor: (colorHex: string) -> (),
	onFinish: (finish: Types.PaintFinish) -> (),
	onReset: () -> (),
	onConfirm: () -> (),
	onClose: () -> (),
	-- Reports the share of the screen the panel covers, as fractions.
	onLayout: (right: number, bottom: number) -> (),
}

export type PaintPanel = {
	open: () -> (),
	close: () -> (),
	render: (state: State) -> (),
}

local PaintPanel = {}

local function selectionStroke(): any
	return Elements.create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Elements.Colors.accent,
		Thickness = 3,
		Enabled = false,
	})
end

local function setEnabled(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.Interactable = enabled
	button.TextTransparency = if enabled then 0 else 0.5
	button.BackgroundTransparency = if enabled then 0 else 0.7
end

function PaintPanel.new(parent: GuiObject | ScreenGui, callbacks: Callbacks): PaintPanel
	local strokesByColor: { [string]: any } = {}
	local strokesByFinish: { [string]: any } = {}
	local namesByColor: { [string]: string } = {}
	local firstSwatch: GuiObject? = nil

	local panel = Elements.create("Frame", {
		Name = "PaintPanel",
		Active = true,
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Elements.Colors.surface,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Visible = false,
		Parent = parent,
	}, { Elements.corner(12), Elements.padding(PADDING) })

	local title = Elements.label({
		Name = "Title",
		Size = UDim2.new(1, -HEADER_HEIGHT - 8, 0, HEADER_HEIGHT),
		Font = Elements.Fonts.strong,
		TextSize = 22,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	Elements.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(HEADER_HEIGHT, HEADER_HEIGHT),
		Text = "X",
		Parent = panel,
	}, callbacks.onClose)

	local options = Elements.create("ScrollingFrame", {
		Name = "Options",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(0, HEADER_HEIGHT + 8),
		ScrollBarImageColor3 = Elements.Colors.mutedText,
		ScrollBarThickness = 5,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false,
		Size = UDim2.new(1, 0, 1, -(HEADER_HEIGHT + FOOTER_HEIGHT + 16)),
		Parent = panel,
	}, {
		Elements.create("UIListLayout", {
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Elements.create("UIPadding", {
			-- Leaves room for the selection outline, which is drawn outside the button.
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
		}),
	})

	local colorLabel = Elements.label({
		Name = "ColorLabel",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = options,
	})

	local swatchGrid = Elements.create("Frame", {
		Name = "Swatches",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		Parent = options,
	}, {
		Elements.create("UIGridLayout", {
			CellPadding = UDim2.fromOffset(10, 10),
			CellSize = UDim2.fromOffset(Elements.TOUCH_TARGET, Elements.TOUCH_TARGET),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for order, swatch in PaintConfig.swatches do
		local stroke = selectionStroke()
		local button = Elements.button({
			Name = swatch.name,
			BackgroundColor3 = Color3.fromHex(swatch.colorHex),
			LayoutOrder = order,
			Text = "",
			Parent = swatchGrid,
		}, function()
			callbacks.onColor(swatch.colorHex)
		end)
		stroke.Parent = button
		strokesByColor[swatch.colorHex] = stroke
		namesByColor[swatch.colorHex] = swatch.name
		firstSwatch = firstSwatch or button
	end

	Elements.label({
		Name = "FinishLabel",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 20),
		Text = "Finish",
		Parent = options,
	})
	local finishRow = Elements.create("Frame", {
		Name = "Finishes",
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, Elements.TOUCH_TARGET),
		Parent = options,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for order, finish in PaintConfig.finishOrder do
		local stroke = selectionStroke()
		local button = Elements.button({
			Name = finish,
			LayoutOrder = order,
			Size = UDim2.fromScale(0.3, 1),
			Text = PaintConfig.finishes[finish].displayName,
			Parent = finishRow,
		}, function()
			callbacks.onFinish(finish :: Types.PaintFinish)
		end)
		stroke.Parent = button
		strokesByFinish[finish] = stroke
	end

	local message = Elements.label({
		Name = "Message",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -(Elements.TOUCH_TARGET + 6)),
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	local resetButton = Elements.button({
		Name = "Reset",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.36, -5, 0, Elements.TOUCH_TARGET),
		Text = "Reset",
		Parent = panel,
	}, callbacks.onReset)
	local confirmButton = Elements.button({
		Name = "Confirm",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Elements.Colors.accent,
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.64, -5, 0, Elements.TOUCH_TARGET),
		Text = "Confirm",
		TextColor3 = Elements.Colors.onAccent,
		Parent = panel,
	}, callbacks.onConfirm)

	local function layout()
		local screen = parent.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return
		end

		panel.Position = UDim2.new(1, -MARGIN, 1, -MARGIN)
		if screen.Y > screen.X then
			panel.Size = UDim2.new(1, -2 * MARGIN, TALL_SHEET_SHARE, 0)
			callbacks.onLayout(0, TALL_SHEET_SHARE)
		else
			local width = math.clamp(screen.X * 0.28, 270, 340)
			panel.Size = UDim2.new(0, width, 1, -2 * MARGIN)
			callbacks.onLayout((width + MARGIN) / screen.X, 0)
		end
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if panel.Visible then
			layout()
		end
	end)

	return {
		open = function()
			panel.Visible = true
			layout()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = firstSwatch
			end
		end,

		close = function()
			panel.Visible = false
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(panel) then
				GuiService.SelectedObject = nil
			end
		end,

		render = function(state)
			title.Text = state.title
			colorLabel.Text = `Color: {namesByColor[state.paint.colorHex] or state.paint.colorHex}`
			for colorHex, stroke in strokesByColor do
				stroke.Enabled = colorHex == state.paint.colorHex
			end
			for finish, stroke in strokesByFinish do
				stroke.Enabled = finish == state.paint.finish
			end
			message.Text = state.message
			message.TextColor3 = if state.isError
				then Elements.Colors.danger
				else Elements.Colors.mutedText
			confirmButton.Text = if state.isPending then "Applying..." else "Confirm"
			local canSubmit = state.isChanged and not state.isPending
			confirmButton.TextColor3 = if canSubmit
				then Elements.Colors.onAccent
				else Elements.Colors.text
			setEnabled(confirmButton, canSubmit)
			setEnabled(resetButton, canSubmit)
		end,
	}
end

return PaintPanel
