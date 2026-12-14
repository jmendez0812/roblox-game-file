--[[
	The Paint tab: color swatches and finish choice.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elements = require("./Elements")
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local PaintPage = {}

function PaintPage.new(
	parent: Instance,
	onColor: (colorHex: string) -> (),
	onFinish: (finish: Types.PaintFinish) -> ()
): Elements.Page
	local strokesByColor: { [string]: any } = {}
	local strokesByFinish: { [string]: any } = {}
	local namesByColor: { [string]: string } = {}
	local firstSwatch: GuiObject? = nil

	local frame = Elements.page("Paint", parent, 10)
	local colorLabel = Elements.label({
		Name = "ColorLabel",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = frame,
	})

	local swatchGrid = Elements.create("Frame", {
		Name = "Swatches",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		Parent = frame,
	}, {
		Elements.create("UIGridLayout", {
			CellPadding = UDim2.fromOffset(10, 10),
			CellSize = UDim2.fromOffset(Elements.TOUCH_TARGET, Elements.TOUCH_TARGET),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for order, swatch in PaintConfig.swatches do
		local button = Elements.button({
			Name = swatch.name,
			BackgroundColor3 = Color3.fromHex(swatch.colorHex),
			LayoutOrder = order,
			Text = "",
			Parent = swatchGrid,
		}, function()
			onColor(swatch.colorHex)
		end)
		strokesByColor[swatch.colorHex] = Elements.selectionStroke(button)
		namesByColor[swatch.colorHex] = swatch.name
		firstSwatch = firstSwatch or button
	end

	Elements.label({
		Name = "FinishLabel",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 20),
		Text = "Finish",
		Parent = frame,
	})
	local finishRow = Elements.create("Frame", {
		Name = "Finishes",
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, Elements.TOUCH_TARGET),
		Parent = frame,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for order, finish in PaintConfig.finishOrder do
		local button = Elements.button({
			Name = finish,
			LayoutOrder = order,
			Size = UDim2.fromScale(0.3, 1),
			Text = PaintConfig.finishes[finish].displayName,
			Parent = finishRow,
		}, function()
			onFinish(finish :: Types.PaintFinish)
		end)
		strokesByFinish[finish] = Elements.selectionStroke(button)
	end

	return {
		frame = frame,
		firstOption = firstSwatch,
		render = function(build)
			local paint = build.paint
			colorLabel.Text = `Color: {namesByColor[paint.colorHex] or paint.colorHex}`
			for colorHex, stroke in strokesByColor do
				stroke.Enabled = colorHex == paint.colorHex
			end
			for finish, stroke in strokesByFinish do
				stroke.Enabled = finish == paint.finish
			end
		end,
	}
end

return PaintPage
