--[[
	The lobby's design system: colours, type, spacing, motion and the components every lobby screen
	is built from, so the menu, its screens and the matchmaking panel look and behave as one.

	Sizes are in design units. MainMenu scales the whole interface with one UIScale, so a design
	unit is a pixel on a 1280 x 720 screen. Phones keep it near full size and get a compact layout,
	so text stays readable and buttons stay large enough for a finger.

	Every button can be reached with a gamepad, shows hover, press, selection and disabled states,
	and plays the matching UI sound.
]]

local TweenService = game:GetService("TweenService")

local Elements = require("../Elements")
local UiSounds = require("../UiSounds")

local Style = {}

Style.Colors = {
	background = Color3.fromHex("#101419"),
	surface = Color3.fromHex("#191F26"),
	panel = Color3.fromHex("#202832"),
	raised = Color3.fromHex("#2A3440"),
	stroke = Color3.fromHex("#33404D"),
	accent = Color3.fromHex("#299DFF"),
	accentSoft = Color3.fromHex("#65C7FF"),
	onAccent = Color3.fromHex("#06121F"),
	text = Color3.fromHex("#FFFFFF"),
	mutedText = Color3.fromHex("#AAB6C2"),
	success = Color3.fromHex("#35C78A"),
	warning = Color3.fromHex("#E8AD4B"),
	danger = Color3.fromHex("#E45B63"),
}

Style.Fonts = {
	-- Wide and technical, for titles and numbers.
	display = Enum.Font.Michroma,
	body = Enum.Font.BuilderSansMedium,
	strong = Enum.Font.BuilderSansBold,
	heavy = Enum.Font.BuilderSansExtraBold,
}

Style.Radius = { small = 6, medium = 10, large = 14 }
Style.Space = { xs = 4, s = 8, m = 12, l = 20, xl = 28 }
-- Smallest comfortable finger target, in design units.
Style.TOUCH_TARGET = 48

Style.Motion = {
	fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	medium = TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
	slow = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
}

export type ButtonKind = "primary" | "secondary" | "ghost" | "danger"
export type TextKind = "display" | "title" | "heading" | "body" | "caption" | "overline"

Style.create = Elements.create

-- Design size the interface is laid out for. Smaller screens see fewer design units.
local DESIGN_WIDTH = 1280
local DESIGN_HEIGHT = 600
local MIN_SCALE = 0.5
local MAX_SCALE = 1.6
-- Shrinking further makes text too small to read on a phone: 13-unit captions would be 11 pixels.
local READABLE_SCALE = 0.85
-- The compact layout needs this many design units of height. Below it, readability gives way.
local COMPACT_MIN_HEIGHT = 340

-- A frame that fills `screen` and scales everything inside it with one UIScale, so children can
-- use design units. Calls `onResize` with the frame's size in design units now and after every
-- change of screen size.
function Style.canvas(screen: ScreenGui, onResize: (size: Vector2) -> ()): Frame
	local scale = Elements.create("UIScale", {})
	local canvas = Elements.create("Frame", {
		Name = "Canvas",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = screen,
	}, { scale })
	local function fit()
		local pixels = screen.AbsoluteSize
		if pixels.X <= 0 or pixels.Y <= 0 then
			return
		end
		local factor = math.clamp(
			math.min(pixels.X / DESIGN_WIDTH, pixels.Y / DESIGN_HEIGHT),
			MIN_SCALE,
			MAX_SCALE
		)
		-- On short screens, phones above all, keep text readable and let the layout go compact
		-- instead of shrinking it all.
		factor = math.max(factor, math.min(READABLE_SCALE, pixels.Y / COMPACT_MIN_HEIGHT))
		scale.Scale = factor
		canvas.Size = UDim2.fromScale(1 / factor, 1 / factor)
		onResize(pixels / factor)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	task.defer(fit)
	return canvas
end

function Style.tween(instance: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local tween = TweenService:Create(instance, info, goal)
	tween:Play()
	return tween
end

function Style.corner(radius: number): Instance
	return Elements.create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Style.stroke(color: Color3, thickness: number?, transparency: number?): Instance
	return Elements.create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	})
end

function Style.padding(vertical: number, horizontal: number?): Instance
	local across = UDim.new(0, horizontal or vertical)
	return Elements.create("UIPadding", {
		PaddingTop = UDim.new(0, vertical),
		PaddingBottom = UDim.new(0, vertical),
		PaddingLeft = across,
		PaddingRight = across,
	})
end

function Style.list(gap: number, direction: Enum.FillDirection?): Instance
	return Elements.create("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

type TextStyle = { size: number, font: Enum.Font, color: Color3 }

local TEXT_SCALE: { [TextKind]: TextStyle } = {
	display = { size = 34, font = Style.Fonts.display, color = Style.Colors.text },
	title = { size = 22, font = Style.Fonts.display, color = Style.Colors.text },
	heading = { size = 18, font = Style.Fonts.heavy, color = Style.Colors.text },
	body = { size = 16, font = Style.Fonts.body, color = Style.Colors.mutedText },
	caption = { size = 13, font = Style.Fonts.body, color = Style.Colors.mutedText },
	overline = { size = 12, font = Style.Fonts.strong, color = Style.Colors.accentSoft },
}

-- A text label. `kind` picks size, font and colour from the type scale.
function Style.text(kind: TextKind, text: string, properties: { [string]: any }?): TextLabel
	local entry = TEXT_SCALE[kind]
	local label = Elements.create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromScale(1, 0),
		Font = entry.font,
		TextSize = entry.size,
		TextColor3 = entry.color,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
	})
	if properties then
		for name, value in properties do
			label[name] = value
		end
	end
	return label
end

-- Layout helpers return Instance, so a children list can start with one and mix other classes.

-- A dark rounded surface with a faint outline.
function Style.panel(properties: { [string]: any }, children: { any }?): Frame
	local frame = Elements.create("Frame", {
		BackgroundColor3 = Style.Colors.panel,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
	}, { Style.corner(Style.Radius.large), Style.stroke(Style.Colors.stroke, 1, 0.3) })
	for name, value in properties do
		frame[name] = value
	end
	if children then
		for _, child in children do
			child.Parent = frame
		end
	end
	return frame
end

local BUTTON_COLORS: { [ButtonKind]: { Color3 } } = {
	primary = { Style.Colors.accent, Style.Colors.onAccent, Color3.fromHex("#4BB0FF") },
	secondary = { Style.Colors.raised, Style.Colors.text, Color3.fromHex("#354252") },
	ghost = { Style.Colors.surface, Style.Colors.text, Style.Colors.raised },
	danger = { Color3.fromHex("#3A2329"), Style.Colors.danger, Color3.fromHex("#4A2A31") },
}

-- The outline a gamepad shows on the selected control.
local function selectionOutline(): Frame
	return Elements.create("Frame", {
		Name = "Selection",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, {
		Style.corner(Style.Radius.medium),
		Style.stroke(Style.Colors.accentSoft, 3),
	})
end

-- A button with hover, press, selection and disabled states. Use Style.setEnabled to disable it.
function Style.button(
	kind: ButtonKind,
	properties: { [string]: any },
	onActivated: () -> ()
): TextButton
	local colors = BUTTON_COLORS[kind]
	local scale = Elements.create("UIScale", {})
	local button: TextButton

	local function isEnabled(): boolean
		return button:GetAttribute("Disabled") ~= true
	end
	-- Made through Elements.button, like every other button in the game, so the Studio tests can
	-- press it.
	button = Elements.button({
		AutoButtonColor = false,
		BackgroundColor3 = colors[1],
		Font = Style.Fonts.heavy,
		TextColor3 = colors[2],
		TextSize = 17,
		Selectable = true,
		SelectionImageObject = selectionOutline(),
	}, function()
		if not isEnabled() then
			return
		end
		UiSounds.play(if kind == "primary" then "Confirm" else "Select")
		scale.Scale = 0.96
		Style.tween(scale, Style.Motion.medium, { Scale = 1 })
		onActivated()
	end)
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, Style.Radius.medium)
	end
	scale.Parent = button
	for name, value in properties do
		(button :: any)[name] = value
	end

	button.MouseEnter:Connect(function()
		if isEnabled() then
			Style.tween(button, Style.Motion.fast, { BackgroundColor3 = colors[3] })
			UiSounds.play("Hover")
		end
	end)
	button.MouseLeave:Connect(function()
		if isEnabled() then
			Style.tween(button, Style.Motion.fast, { BackgroundColor3 = colors[1] })
		end
	end)
	return button
end

function Style.setEnabled(button: GuiButton, enabled: boolean)
	button:SetAttribute("Disabled", not enabled)
	button.Active = enabled
	button.Selectable = enabled
	button.BackgroundTransparency = if enabled then 0 else 0.55
	if button:IsA("TextButton") then
		button.TextTransparency = if enabled then 0 else 0.5
	end
end

-- A small rounded label, such as "SESSION ONLY" or "COMING SOON".
function Style.tag(text: string, color: Color3): TextLabel
	return Elements.create("TextLabel", {
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = color,
		BackgroundTransparency = 0.82,
		Size = UDim2.fromOffset(0, 22),
		Font = Style.Fonts.strong,
		Text = text,
		TextColor3 = color,
		TextSize = 12,
	}, { Style.corner(11), Style.padding(0, 10) })
end

export type ProgressBar = { frame: Frame, set: (fraction: number) -> () }

function Style.progressBar(height: number, color: Color3?): ProgressBar
	local fill = Elements.create("Frame", {
		Name = "Fill",
		BackgroundColor3 = color or Style.Colors.accent,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
	}, { Style.corner(height // 2) })
	local frame = Elements.create("Frame", {
		BackgroundColor3 = Style.Colors.raised,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height),
	}, { Style.corner(height // 2), fill })
	return {
		frame = frame,
		set = function(fraction)
			Style.tween(fill, Style.Motion.medium, {
				Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1),
			})
		end,
	}
end

-- A labelled number, for statistics.
function Style.statTile(label: string, value: string): (Frame, TextLabel)
	local valueLabel = Style.text("title", value, { LayoutOrder = 1 })
	local tile = Style.panel({
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Style.Colors.surface,
		Size = UDim2.new(0.5, -Style.Space.s // 2, 0, 0),
	}, {
		Style.padding(Style.Space.m, Style.Space.l),
		Style.list(Style.Space.xs),
		Style.text("overline", string.upper(label), { LayoutOrder = 0 }),
		valueLabel,
	})
	return tile, valueLabel
end

-- What a screen shows when it has nothing to show yet. Says why, never pretends.
function Style.emptyState(title: string, body: string): Frame
	return Style.panel({
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Style.Colors.surface,
		Size = UDim2.fromScale(1, 0),
	}, {
		Style.padding(Style.Space.l),
		Style.list(Style.Space.s),
		Style.text("heading", title, { LayoutOrder = 1 }),
		Style.text("body", body, { LayoutOrder = 2 }),
	})
end

return Style
