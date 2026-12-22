-- The garage-only backpack tool and its live work order.
local RS = game:GetService("ReplicatedStorage")
local E = require("./Elements")
local Parts = require(RS.Shared.Config.PartConfig)
local Workshop = require(RS.Shared.Config.Workshop)
local player = game:GetService("Players").LocalPlayer
local Remote = require("../Network/RemoteClient")
local Tablet = {}
local cyan = Color3.fromHex("#5DE0EB")
local muted = Color3.fromHex("#9DAEBD")
local ink = Color3.fromHex("#0C141F")
local surface = Color3.fromHex("#182838")
local white = Color3.fromHex("#EDF4FB")

local function details(order: any, id: string): string
	local draft = order.draft
	if id == "Paint" then
		return draft.paint.finish .. "    " .. draft.paint.colorHex
	end
	if id == "Suspension" then
		return draft.suspension
	end
	local names = {}
	for slot, part in draft.parts do
		if part ~= order.original.parts[slot] and Workshop.department(slot) == id then
			table.insert(names, Parts[part].displayName)
		end
	end
	table.sort(names)
	return table.concat(names, "  /  ")
end

function Tablet.new(screen: ScreenGui, action: () -> (), available: () -> boolean)
	local panel = E.create("Frame", {
		Name = "WorkOrder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(466, 458),
		BackgroundColor3 = ink,
		Visible = false,
		ZIndex = 6,
		Parent = screen,
	}, {
		E.corner(20),
		E.create("UIStroke", { Color = Color3.fromHex("#486677"), Thickness = 3 }),
	})
	local scale = E.create("UIScale", { Parent = panel })
	local function fit()
		panel.Position = UDim2.fromScale(if screen.AbsoluteSize.X > 1050 then 0.76 else 0.5, 0.5)
		scale.Scale =
			math.min(1, (screen.AbsoluteSize.X - 24) / 466, (screen.AbsoluteSize.Y - 20) / 458)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local function text(
		parent: Instance,
		title: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number,
		color: Color3
	)
		return E.label({
			Text = title,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			TextSize = size,
			TextColor3 = color,
			Font = E.Fonts.strong,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = parent,
		})
	end
	text(panel, "TUNER SHOP    /    WORK ORDER", 22, 14, 370, 22, 14, cyan)
	local vehicle = text(panel, "", 22, 40, 373, 34, 26, white)
	local status = text(panel, "", 22, 80, 420, 25, 16, muted)
	local list = E.create("ScrollingFrame", {
		Name = "Checklist",
		Position = UDim2.fromOffset(20, 115),
		Size = UDim2.fromOffset(426, 262),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		Parent = panel,
	}, { E.create("UIListLayout", { Padding = UDim.new(0, 6) }) })
	local function row(index: number, name: string, detail: string, state: string, color: Color3)
		local frame = E.create("Frame", {
			Name = "Step" .. index,
			Size = UDim2.new(1, -7, 0, 60),
			BackgroundColor3 = surface,
			Parent = list,
		}, { E.corner(9) })
		E.create("Frame", {
			Position = UDim2.fromOffset(8, 9),
			Size = UDim2.fromOffset(4, 42),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = frame,
		}, { E.corner(2) })
		text(frame, name, 24, 5, 274, 24, 17, white)
		text(frame, detail, 24, 29, 286, 22, 14, muted)
		local tag = text(frame, state, 312, 15, 94, 30, 14, color)
		tag.TextXAlignment = Enum.TextXAlignment.Center
	end
	local tool: Tool? = nil
	local function display(show: boolean)
		if panel.Visible == show then
			return
		end
		panel.Visible = show
		task.spawn(Remote.invoke, "WorkshopCase", if show then "Tablet" else "Stow")
	end
	local function close()
		display(false)
		if tool and tool.Parent == player.Character then
			tool.Parent = player:FindFirstChildOfClass("Backpack")
		end
	end
	E.button({
		Name = "CloseOrder",
		Text = "X",
		Size = UDim2.fromOffset(46, 46),
		Position = UDim2.fromOffset(402, 16),
		BackgroundColor3 = surface,
		Parent = panel,
	}, close)
	local go = E.button({
		Name = "TabletAction",
		Text = "Customize",
		Position = UDim2.fromOffset(20, 389),
		Size = UDim2.fromOffset(426, 50),
		BackgroundColor3 = cyan,
		TextColor3 = ink,
		Parent = panel,
	}, function()
		close()
		action()
	end)
	local last = ""
	local lastOrder: any = nil
	local function update(enabled: boolean, name: string, order: any, main: string)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not enabled or not backpack or not available() or (order and order.busy) then
			display(false)
			lastOrder = nil
			last = ""
			if tool then
				tool:Destroy()
				tool = nil
			end
			return
		end
		if not tool or not tool.Parent then
			local device = Instance.new("Tool")
			device.Name = "Tablet"
			device.ToolTip = "Tuner Shop work order"
			device.CanBeDropped = false
			device.RequiresHandle = false
			device.Equipped:Connect(function()
				if available() then
					display(true)
				end
			end)
			device.Unequipped:Connect(function()
				display(false)
			end)
			device.Parent = backpack
			tool = device
		end
		go.Text = main
		local key = name
			.. (if order then tostring(order.index) .. table.concat(order.route) else "idle")
		if key == last and order == lastOrder then
			return
		end
		last = key
		lastOrder = order
		vehicle.Text = name
		for _, v in list:GetChildren() do
			if v:IsA("Frame") then
				v:Destroy()
			end
		end
		if not order then
			status.Text = "No active order"
			row(1, "Design", "Choose parts in Customize, then tap Shop run.", "01", cyan)
			row(2, "Collect", "Follow each marker to a parts counter.", "02", muted)
			row(3, "Install", "Bring the cases back to your car.", "03", muted)
		else
			local total = #order.route
			status.Text = string.format("%d of %d departments collected", order.index - 1, total)
			for i, id in order.route do
				local station = Workshop.stations[id]
				row(
					i,
					station.label,
					details(order, id),
					if i < order.index
						then "PACKED"
						elseif i == order.index then "NEXT"
						else "WAITING",
					if i < order.index
						then Color3.fromHex("#6DE2AE")
						elseif i == order.index then Color3.fromHex(station.color)
						else muted
				)
			end
			row(
				total + 1,
				string.format("Your bay %02d", tonumber(order.car:GetAttribute("BayNumber")) or 0),
				"Install the full order",
				if order.index > total then "READY" else "LAST",
				cyan
			)
		end
		list.CanvasPosition = Vector2.new(0, if order then math.max(0, order.index - 3) * 66 else 0)
	end
	return { update = update, close = close }
end
return Tablet
