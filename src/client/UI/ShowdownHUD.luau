local RS = game:GetService("ReplicatedStorage")
local Cars = require(RS.Shared.Config.VehicleConfig)
local Themes = require(RS.Shared.Config.ThemeConfig)
local Style = require("./Lobby/Style")
local Tween = game:GetService("TweenService")
local ink = Color3.fromHex("09121E")
local white = Color3.fromHex("F3F7FA")
local muted = Color3.fromHex("B2C7D7")
local cyan = Color3.fromHex("66E4FF")
local amber = Color3.fromHex("FFCA76")
local function box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local p = Instance.new("Frame")
	p.BorderSizePixel = 0
	p.Position = UDim2.fromOffset(x, y)
	p.Size = UDim2.fromOffset(w, h)
	p.BackgroundColor3 = color
	p.BackgroundTransparency = 0.07
	p.Parent = parent
	return p
end
local function text(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	color: Color3
)
	local label = Style.text("heading", value, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		AutomaticSize = Enum.AutomaticSize.None,
		TextColor3 = color,
		TextSize = size,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = parent,
	})
	return label
end

return function(
	root: Frame,
	state: any,
	voting: boolean,
	skip: () -> (),
	leave: () -> (),
	reduced: boolean
)
	local results = state.phase == "Results"
	local intro = state.phase == "Intro"
	local rows = state.rows
	local top = box(root, 12, 8, 876, 55, ink)
	top.Name = "Entry"
	box(top, 0, 0, 5, 55, cyan)
	text(top, "SHOWDOWN", 18, 3, 160, 27, 20, white)
	text(
		top,
		if state.spectator then "LIVE   /   SPECTATOR" else "LIVE   /   UNRANKED",
		18,
		28,
		173,
		21,
		13,
		cyan
	)
	local heading = text(top, "", 203, 1, 443, 31, 21, white)
	heading.Name = "Headline"
	local status = text(top, "", 203, 29, 443, 22, 14, muted)
	local clock = text(top, "", 785, 4, 88, 44, 23, white)
	local line = box(top, 0, 54, 876, 3, cyan)
	local function action(name: string, caption: string, x: number, fn: () -> ())
		return Style.button("secondary", {
			Name = name,
			Text = caption,
			TextSize = 15,
			Position = UDim2.fromOffset(x, 7),
			Size = UDim2.fromOffset(106, 40),
			Parent = top,
		}, fn)
	end
	local skipButton: TextButton
	skipButton = action("SkipShot", "SKIP   ›", 663, function()
		skip()
		skipButton.Visible = false
	end)
	if state.spectator then
		action("LeaveShow", "LEAVE", 550, leave)
		heading.Size = UDim2.fromOffset(335, 31)
		status.Size = UDim2.fromOffset(335, 22)
	end
	if voting then
		box(root, 473, 94, 412, 369, ink)
	end
	local strap = box(root, 12, 428, if voting then 444 else 620, 80, ink)
	box(strap, 0, 0, 5, 80, cyan)
	local name = text(strap, "", 17, 4, if voting then 419 else 586, 40, 26, white)
	local detail = text(strap, "", 17, 44, if voting then 419 else 586, 27, 16, cyan)
	detail.Name = "BuildDetail"
	local tiles: { Frame } = {}
	if results then
		strap.Visible = false
		local compact = #rows > 2
		for i, row in rows do
			local x = if compact then 481 else 12 + (i - 1) * 445
			local y = if compact then 78 + (i - 1) * 35 else 406
			local h = if compact then 33 else 102
			local tile = box(root, x, y, if compact then 407 else 431, h, ink)
			tile.Visible = false
			table.insert(tiles, tile)
			local color = if row.rank == 1 and not state.message then amber else muted
			box(tile, 0, 0, 4, h, color)
			local title = if state.message
				then "ENTRY"
				elseif row.rank == 1 then "FIRST"
				elseif row.rank == 2 then "RUNNER-UP"
				else "PLACE " .. row.rank
			local vehicle = Cars[state.roster[row.slot].vehicle].displayName
			local score = if row.count == 0 then "—" else string.format("%.2f", row.score / 100)
			if compact then
				text(tile, "#" .. row.rank, 10, 0, 39, h, 16, color)
				text(tile, row.name, 51, 0, 143, h, 16, white)
				text(tile, vehicle, 198, 0, 141, h, 14, muted)
				text(tile, score, 347, 0, 60, h, 16, color)
			else
				text(
					tile,
					string.format("%s   /   BUILD %02d", title, row.slot),
					16,
					4,
					272,
					21,
					13,
					color
				)
				text(tile, row.name, 16, 23, 290, 29, 22, white)
				text(tile, vehicle, 16, 51, 290, 23, 16, muted)
				text(tile, row.breakdown or "", 16, 74, 404, 22, 14, cyan)
				text(tile, score, 316, 14, 106, 39, 30, color)
				text(
					tile,
					if row.count == 0 then "NO VOTES" else "OUT OF 5",
					316,
					49,
					105,
					22,
					13,
					muted
				)
			end
		end
	end
	local theme = Themes[state.theme].displayName
	local function update(
		side: number,
		left: number,
		right: number?,
		mod: string?,
		decision: boolean
	)
		if results then
			for i, tile in tiles do
				tile.Visible = decision
				if decision and not reduced then
					local pos = tile.Position
					tile.Position = pos + UDim2.fromOffset(0, 12)
					Tween:Create(
						tile,
						TweenInfo.new(
							0.3,
							Enum.EasingStyle.Quad,
							Enum.EasingDirection.Out,
							0,
							false,
							(i - 1) * 0.04
						),
						{ Position = pos }
					):Play()
				end
			end
			local tie = rows[2] and rows[2].rank == 1
			heading.Text = if not decision
				then "JUDGING COMPLETE"
				elseif state.message then "NO WINNER"
				elseif tie then "SHARED FIRST PLACE"
				else rows[1].name .. " wins"
			heading.TextColor3 = if decision and not state.message then amber else white
			status.Text = state.message or (theme .. "   /   " .. state.count .. " builds")
			line.BackgroundColor3 = heading.TextColor3
		else
			local slot = if side == 2 then right or left else left
			local entry = state.roster[slot]
			heading.Text = theme
			status.Text = if intro
				then "STARTING GRID"
				else string.format(
					"BUILD %02d / %02d    •    %s",
					slot,
					state.count,
					if voting
						then "RATE THIS BUILD"
						elseif state.voted then "VOTE RECORDED"
						elseif state.slot == slot then "YOUR BUILD"
						else string.upper(state.phase)
				)
			if side == 0 and right then
				name.Text = entry.name .. "   /   " .. state.roster[right].name
				detail.Text = Cars[entry.vehicle].displayName
					.. "    ×    "
					.. Cars[state.roster[right].vehicle].displayName
			else
				name.Text = if intro then entry.name else Cars[entry.vehicle].displayName
				detail.Text = mod
					or (
						if intro
							then Cars[entry.vehicle].displayName
							else "BUILD " .. slot .. "    /    " .. theme
					)
			end
			if not reduced then
				strap.Position = UDim2.fromOffset(-6, 428)
				Tween:Create(
					strap,
					TweenInfo.new(0.26, Enum.EasingStyle.Quad),
					{ Position = UDim2.fromOffset(12, 428) }
				):Play()
			end
		end
	end
	return {
		root = root,
		clock = clock,
		update = update,
		split = voting or (results and #rows > 2),
		progress = function(t: number)
			line.Size = UDim2.new(t, 0, 0, 3)
		end,
	}
end
