--[[
	The dashboard shown while driving: a dial with speed outside and engine speed inside, the gear,
	the handbrake light, and buttons for the actions that also have keys.

	It only displays what it is given. Pieces are changed only when their value changes.
]]

local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local DrivingInput = require("../Controllers/DrivingInput")
local Elements = require("./Elements")

export type Reading = {
	mph: number,
	rpm: number,
	label: string,
	gear: number,
	handbrake: boolean,
}
export type DrivingHud = {
	setVisible: (visible: boolean) -> (),
	setLimits: (topMph: number, redlineRpm: number) -> (),
	setMessage: (text: string) -> (),
	render: (reading: Reading) -> (),
}

local DIAL_SIZE = 236
-- Measured clockwise from the top. The gap at the bottom holds the gear.
local START_ANGLE = -130
local END_ANGLE = 130
local SPEED_TICKS = 55
local SPEED_NUMBERS = 7
local RPM_TICKS = 36
local REDLINE_SHARE = 0.88
local OFF_TRANSPARENCY = 0.82
-- Screens shorter than this get a smaller dial.
local FULL_SIZE_HEIGHT = 700
local MIN_SCALE = 0.6
local MESSAGE_SECONDS = 2.5

local BUTTONS: { { command: DrivingInput.Command, text: string, key: string, pad: string } } = {
	{ command = "Exit", text = "Exit", key = "E", pad = "X" },
	{ command = "Reset", text = "Reset", key = "R", pad = "Down" },
	{ command = "CameraDistance", text = "Camera", key = "V", pad = "Up" },
	{ command = "CameraCenter", text = "Center view", key = "F", pad = "R3" },
}

local DrivingHud = {}

-- A point on the dial, `radius` pixels from its center.
local function onDial(angle: number, radius: number): UDim2
	local radians = math.rad(angle)
	return UDim2.new(0.5, math.sin(radians) * radius, 0.5, -math.cos(radians) * radius)
end

local function addTicks(
	dial: Instance,
	name: string,
	count: number,
	radius: number,
	style: (index: number) -> (UDim2, Color3)
): (share: number) -> ()
	local ticks: { Frame } = {}
	for index = 1, count do
		local angle = START_ANGLE + (END_ANGLE - START_ANGLE) * (index - 1) / (count - 1)
		local size, color = style(index)
		ticks[index] = Elements.create("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			BackgroundTransparency = OFF_TRANSPARENCY,
			BorderSizePixel = 0,
			Position = onDial(angle, radius),
			Rotation = angle,
			Size = size,
			Parent = dial,
		})
	end

	-- Lights a share of the ticks, touching only those that change.
	local lit = 0
	return function(share: number)
		local wanted = math.clamp(math.round(share * count), 0, count)
		while lit < wanted do
			lit += 1
			ticks[lit].BackgroundTransparency = 0
		end
		while lit > wanted do
			ticks[lit].BackgroundTransparency = OFF_TRANSPARENCY
			lit -= 1
		end
	end
end

local function centered(
	parent: Instance,
	name: string,
	y: number,
	height: number,
	size: number
): TextLabel
	return Elements.label({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, y),
		Size = UDim2.fromOffset(110, height),
		TextSize = size,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = parent,
	})
end

-- Calls `change` only when the value differs from the last one.
local function onChange<T>(change: (value: T) -> ()): (value: T) -> ()
	local last: T? = nil
	return function(value: T)
		if value ~= last then
			last = value
			change(value)
		end
	end
end

local function addButtons(screen: Instance, onCommand: (DrivingInput.Command) -> ())
	local row = Elements.create("Frame", {
		Name = "Actions",
		AnchorPoint = Vector2.new(0, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 1, -20),
		Parent = screen,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local labels: { () -> () } = {}
	for order, item in BUTTONS do
		local button = Elements.button({
			Name = item.command,
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Elements.Colors.surface,
			BackgroundTransparency = 0.25,
			LayoutOrder = order,
			-- The gamepad drives, so its buttons must never select these.
			Selectable = false,
			TextSize = 15,
			Parent = row,
		}, function()
			onCommand(item.command)
		end)
		Elements.create("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
			Parent = button,
		})
		table.insert(labels, function()
			local preferred = UserInputService.PreferredInput
			local isTouch = preferred == Enum.PreferredInput.Touch
			local hint = if preferred == Enum.PreferredInput.Gamepad then item.pad else item.key
			button.Text = if isTouch then item.text else `{item.text}  [{hint}]`
			button.Size = UDim2.fromOffset(0, if isTouch then Elements.TOUCH_TARGET else 34)
		end)
	end
	local function refresh()
		for _, label in labels do
			label()
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	refresh()
end

local function addDial(screen: ScreenGui): Frame
	local dial = Elements.create("Frame", {
		Name = "Dial",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Elements.Colors.surface,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Position = UDim2.new(1, -22, 1, -18),
		Size = UDim2.fromOffset(DIAL_SIZE, DIAL_SIZE),
		Parent = screen,
	}, {
		Elements.create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Elements.create("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#8C949C")),
			Rotation = 90,
		}),
		Elements.create("UIStroke", {
			Color = Elements.Colors.mutedText,
			Thickness = 1.5,
			Transparency = 0.55,
		}),
	})
	local scale = Elements.create("UIScale", { Parent = dial })
	local function fit()
		local camera = Workspace.CurrentCamera
		local height = if camera then camera.ViewportSize.Y else FULL_SIZE_HEIGHT
		scale.Scale = math.clamp(height / FULL_SIZE_HEIGHT, MIN_SCALE, 1)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return dial
end

function DrivingHud.new(parent: Instance, onCommand: (DrivingInput.Command) -> ()): DrivingHud
	local screen = Elements.create("ScreenGui", {
		Name = "Driving",
		Enabled = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
	addButtons(screen, onCommand)
	local dial = addDial(screen)
	local colors = Elements.Colors
	local topMph, redline = 100, 7000

	local lightSpeed = addTicks(dial, "SpeedTick", SPEED_TICKS, 107, function(index)
		local isMajor = (index - 1) % ((SPEED_TICKS - 1) / (SPEED_NUMBERS - 1)) == 0
		return UDim2.fromOffset(3, if isMajor then 13 else 8), colors.accent
	end)
	local lightRpm = addTicks(dial, "RpmTick", RPM_TICKS, 68, function(index)
		local isHigh = index / RPM_TICKS > REDLINE_SHARE
		return UDim2.fromOffset(3, 7), if isHigh then colors.danger else colors.text
	end)
	local numbers: { TextLabel } = {}
	for index = 1, SPEED_NUMBERS do
		local share = (index - 1) / (SPEED_NUMBERS - 1)
		numbers[index] = Elements.label({
			Name = "SpeedNumber",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = onDial(START_ANGLE + (END_ANGLE - START_ANGLE) * share, 88),
			Size = UDim2.fromOffset(30, 14),
			TextColor3 = colors.mutedText,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = dial,
		})
	end

	local speed = centered(dial, "Speed", -8, 50, 50)
	speed.Font = Elements.Fonts.strong
	local unit = centered(dial, "Unit", 22, 14, 13)
	unit.Text = "MPH"
	unit.TextColor3 = colors.mutedText
	local engine = centered(dial, "Rpm", 40, 14, 13)
	engine.TextColor3 = colors.mutedText
	local gear = centered(dial, "Gear", 76, 32, 30)
	gear.Font = Elements.Fonts.strong
	gear.TextColor3 = colors.accent

	local handbrake = Elements.label({
		Name = "Handbrake",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Color3.fromHex("#C62828"),
		BackgroundTransparency = 0,
		Font = Elements.Fonts.strong,
		Position = UDim2.new(0.5, 0, 0, -8),
		Size = UDim2.fromOffset(116, 24),
		Text = "HANDBRAKE",
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = dial,
	})
	Elements.corner(6).Parent = handbrake

	local message = Elements.label({
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -90),
		Size = UDim2.new(1, -40, 0, 24),
		Text = "",
		TextStrokeTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = screen,
	})
	local messageCount = 0

	local showSpeed = onChange(function(value: number)
		speed.Text = tostring(value)
	end)
	local showRpm = onChange(function(value: number)
		engine.Text = `{value * 100} RPM`
	end)
	local showGear = onChange(function(value: string)
		gear.Text = value
	end)
	local showHandbrake = onChange(function(value: boolean)
		handbrake.Visible = value
	end)

	return {
		setVisible = function(visible)
			screen.Enabled = visible
			message.Text = ""
		end,
		setLimits = function(newTopMph, newRedline)
			-- Rounded up so the numbers on the dial are whole tens.
			local step = math.ceil(newTopMph / (SPEED_NUMBERS - 1) / 10) * 10
			topMph, redline = step * (SPEED_NUMBERS - 1), newRedline
			for index, label in numbers do
				label.Text = tostring(step * (index - 1))
			end
		end,
		setMessage = function(text)
			message.Text = text
			messageCount += 1
			local current = messageCount
			task.delay(MESSAGE_SECONDS, function()
				if messageCount == current then
					message.Text = ""
				end
			end)
		end,
		render = function(reading)
			showSpeed(math.round(reading.mph))
			showRpm(math.round(reading.rpm / 100))
			showGear(if reading.label == "D" then `D{reading.gear}` else reading.label)
			showHandbrake(reading.handbrake or reading.label == "P")
			lightSpeed(reading.mph / topMph)
			lightRpm(reading.rpm / redline)
		end,
	}
end

return DrivingHud
