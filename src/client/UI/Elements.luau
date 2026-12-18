--[[
	Shared look and building blocks for the interface.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

-- One tab's worth of options in the customization panel.
export type Page = {
	frame: Frame,
	firstOption: GuiObject?,
	render: (build: Types.VehicleBuild) -> (),
}

local Elements = {}

Elements.Colors = {
	surface = Color3.fromHex("#16181C"),
	raised = Color3.fromHex("#262A30"),
	text = Color3.fromHex("#F4F6F8"),
	mutedText = Color3.fromHex("#A9B0B8"),
	accent = Color3.fromHex("#2CC4EA"),
	onAccent = Color3.fromHex("#071318"),
	danger = Color3.fromHex("#FF8A80"),
}

Elements.Fonts = {
	body = Enum.Font.BuilderSansMedium,
	strong = Enum.Font.BuilderSansBold,
}

-- Smallest comfortable size for a finger, in pixels.
Elements.TOUCH_TARGET = 46

-- Creates an instance, sets its properties and parents its children. Parent is set last.
function Elements.create(
	className: string,
	properties: { [string]: any },
	-- Mixed instance types, which Luau would otherwise narrow to the first one's type.
	children: { any }?
): any
	local instance: any = Instance.new(className :: any)
	for name, value in properties do
		if name ~= "Parent" then
			instance[name] = value
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	instance.Parent = properties.Parent
	return instance
end

function Elements.corner(radius: number): Instance
	return Elements.create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Elements.padding(pixels: number): Instance
	local amount = UDim.new(0, pixels)
	return Elements.create("UIPadding", {
		PaddingTop = amount,
		PaddingBottom = amount,
		PaddingLeft = amount,
		PaddingRight = amount,
	})
end

function Elements.label(properties: { [string]: any }): TextLabel
	local label = Elements.create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Elements.Fonts.body,
		TextColor3 = Elements.Colors.text,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	for name, value in properties do
		label[name] = value
	end
	return label
end

function Elements.button(properties: { [string]: any }, onActivated: () -> ()): TextButton
	local button = Elements.create("TextButton", {
		BackgroundColor3 = Elements.Colors.raised,
		BorderSizePixel = 0,
		Font = Elements.Fonts.strong,
		TextColor3 = Elements.Colors.text,
		TextSize = 17,
	}, { Elements.corner(8) })
	for name, value in properties do
		button[name] = value
	end
	button.Activated:Connect(onActivated)
	return button
end

-- Adds the outline that marks a chosen option. Hidden until Enabled is set.
function Elements.selectionStroke(button: GuiObject): UIStroke
	return Elements.create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Elements.Colors.accent,
		Thickness = 3,
		Enabled = false,
		Parent = button,
	})
end

-- A full-width column that grows with its content, with `gap` pixels between rows.
function Elements.page(name: string, parent: Instance, gap: number): Frame
	return Elements.create("Frame", {
		Name = name,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		Visible = false,
		Parent = parent,
	}, {
		Elements.create("UIListLayout", {
			Padding = UDim.new(0, gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
end

return Elements
