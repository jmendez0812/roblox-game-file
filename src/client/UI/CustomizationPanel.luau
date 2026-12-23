--[[
	The customization panel: a tab for paint, for each slot the vehicle offers and for
	suspension, with reset and confirm below.

	It only displays the state given to `render` and reports what the player pressed. On
	wide screens it docks to the right; on tall screens it becomes a sheet at the bottom.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Elements = require("./Elements")
local OptionPage = require("./OptionPage")
local PaintPage = require("./PaintPage")
local TabBar = require("./TabBar")
local PartRules = require(ReplicatedStorage.Shared.Vehicles.PartRules)
local SlotConfig = require(ReplicatedStorage.Shared.Config.SlotConfig)
local SuspensionConfig = require(ReplicatedStorage.Shared.Config.SuspensionConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local MARGIN = 12
local PADDING = 14
local HEADER_HEIGHT = 46
local FOOTER_HEIGHT = 76
local TALL_SHEET_SHARE = 0.46
local PAINT_TAB = "Paint"
local SUSPENSION_TAB = "Suspension"
local SUSPENSION_LABEL = "Stance"

export type State = {
	build: Types.VehicleBuild,
	isChanged: boolean,
	isPending: boolean,
	message: string,
	isError: boolean,
}

export type Callbacks = {
	onColor: (colorHex: string) -> (),
	onFinish: (finish: Types.PaintFinish) -> (),
	onPart: (slot: string, partId: string) -> (),
	onSuspension: (preset: Types.SuspensionPreset) -> (),
	-- The player opened a tab: "Paint", "Suspension" or a part slot.
	onTab: (name: string) -> (),
	onReset: () -> (),
	onConfirm: () -> (),
	onShopRun: () -> (),
	onClose: () -> (),
	-- Reports the share of the screen the panel covers, as fractions.
	onLayout: (right: number, bottom: number) -> (),
}

export type CustomizationPanel = {
	open: (definition: Types.VehicleDefinition) -> (),
	close: () -> (),
	render: (state: State) -> (),
}

local CustomizationPanel = {}

local function setEnabled(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.Interactable = enabled
	button.TextTransparency = if enabled then 0 else 0.5
	button.BackgroundTransparency = if enabled then 0 else 0.7
end

function CustomizationPanel.new(parent: ScreenGui, callbacks: Callbacks): CustomizationPanel
	local pages: { [string]: Elements.Page } = {}

	local panel = Elements.create("Frame", {
		Name = "CustomizationPanel",
		Active = true,
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Elements.Colors.surface,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Visible = false,
		Parent = parent,
	}, { Elements.corner(12), Elements.padding(PADDING) })

	local tabBar = TabBar.new(panel, UDim2.new(1, -HEADER_HEIGHT - 8, 0, HEADER_HEIGHT))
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
		-- Only one page shows at a time, but without a layout the right padding is ignored.
		Elements.create("UIListLayout", {}),
		Elements.create("UIPadding", {
			-- Leaves room for the selection outline, which is drawn outside the button.
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
		}),
	})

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
	local runButton = Elements.button({
		Name = "ShopRun",
		Text = "Shop run",
		TextSize = 15,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0.27, 2, 1, 0),
		Size = UDim2.new(0.36, -4, 0, Elements.TOUCH_TARGET),
		Parent = panel,
	}, callbacks.onShopRun)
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

	local function showTab(name: string)
		for pageName, page in pages do
			page.frame.Visible = pageName == name
		end
		options.CanvasPosition = Vector2.zero
		tabBar.select(name)
	end

	local function addTab(name: string, label: string, page: Elements.Page)
		pages[name] = page
		tabBar.add(name, label, function()
			showTab(name)
			callbacks.onTab(name)
		end)
	end

	local function addSuspensionTab(definition: Types.VehicleDefinition)
		local presets = definition.suspensionPresets
		if #presets < 2 then
			return
		end
		local choices: { OptionPage.Option } = {}
		for _, name in presets do
			table.insert(choices, { id = name, displayName = SuspensionConfig[name].displayName })
		end
		local page = OptionPage.new(options, SUSPENSION_TAB, choices, function(build)
			return build.suspension
		end, function(id)
			callbacks.onSuspension(id :: Types.SuspensionPreset)
		end)
		addTab(SUSPENSION_TAB, SUSPENSION_LABEL, page)
	end

	local function buildTabs(definition: Types.VehicleDefinition)
		tabBar.clear()
		for _, page in pages do
			page.frame:Destroy()
		end
		table.clear(pages)

		addTab(PAINT_TAB, PAINT_TAB, PaintPage.new(options, callbacks.onColor, callbacks.onFinish))
		for _, entry in SlotConfig do
			local slot = entry.slot
			local choices = PartRules.list(definition, slot)
			if #choices > 0 then
				local page = OptionPage.new(options, slot, choices :: { any }, function(build)
					return build.parts[slot]
				end, function(partId)
					callbacks.onPart(slot, partId)
				end)
				addTab(slot, entry.label, page)
			end
		end
		addSuspensionTab(definition)
	end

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
			local width = math.clamp(screen.X * 0.28, 300, 340)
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
		open = function(definition)
			buildTabs(definition)
			showTab(PAINT_TAB)
			panel.Visible = true
			layout()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = pages[PAINT_TAB].firstOption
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
			for _, page in pages do
				page.render(state.build)
			end
			message.Text = state.message
			message.TextColor3 = if state.isError
				then Elements.Colors.danger
				else Elements.Colors.mutedText
			confirmButton.Text = if state.isPending then "Applying..." else "Confirm"
			local canSubmit = state.isChanged and not state.isPending
			local practice = game:GetService("Players").LocalPlayer:GetAttribute("MatchId") == nil
			runButton.Visible = practice
			resetButton.Size =
				UDim2.new(if practice then 0.27 else 0.36, -4, 0, Elements.TOUCH_TARGET)
			confirmButton.Size =
				UDim2.new(if practice then 0.37 else 0.64, -4, 0, Elements.TOUCH_TARGET)
			setEnabled(runButton, canSubmit)
			confirmButton.TextColor3 = if canSubmit
				then Elements.Colors.onAccent
				else Elements.Colors.text
			setEnabled(confirmButton, canSubmit)
			setEnabled(resetButton, canSubmit)
		end,
	}
end

return CustomizationPanel
