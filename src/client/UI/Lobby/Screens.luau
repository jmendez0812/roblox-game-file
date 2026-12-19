--[[
	The main menu's secondary screens: My Garage, Collection, Rankings, Store, Party & Friends,
	Events and Settings. Each one is a scrolling column that MainMenu shows in its content panel.

	Systems that do not exist yet say so plainly. Nothing here pretends to save, sell or rank.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Style = require("./Style")
local ThemeConfig = require(ReplicatedStorage.Shared.Config.ThemeConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleAccess = require(ReplicatedStorage.Shared.Vehicles.VehicleAccess)
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)

local Colors = Style.Colors
local Space = Style.Space

export type Settings = {
	-- Stops the menu camera drift and the turntable.
	reduceMotion: boolean,
	-- Interface sound cues, once they exist.
	interfaceSounds: boolean,
}

export type Context = {
	travel: (destination: Types.LobbyDestination) -> (),
	settings: Settings,
	onSettingsChanged: () -> (),
}

export type Screen = {
	title: string,
	frame: ScrollingFrame,
	-- Called each time the screen opens.
	refresh: (() -> ())?,
	-- Where a gamepad's selection starts.
	firstSelectable: GuiObject?,
}

local Screens = {}

Screens.ORDER = { "Garage", "Collection", "Rankings", "Store", "Party", "Events", "Settings" }

Screens.TITLES = {
	Home = "Home",
	Garage = "My Garage",
	Collection = "Collection",
	Rankings = "Rankings",
	Store = "Store",
	Party = "Party & Friends",
	Events = "Events",
	Settings = "Settings",
}

local function column(): ScrollingFrame
	return Style.create("ScrollingFrame", {
		Name = "Body",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		ScrollBarImageColor3 = Colors.stroke,
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
	}, { Style.list(Space.m), Style.padding(0, 2) })
end

local function add(parent: Instance, order: number, child: any): any
	child.LayoutOrder = order
	child.Parent = parent
	return child
end

-- A row of small cards that wraps, such as vehicles or themes.
local function cardGrid(cellHeight: number): Frame
	return Style.create("Frame", {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
	}, {
		Style.create("UIGridLayout", {
			CellPadding = UDim2.fromOffset(Space.s, Space.s),
			CellSize = UDim2.new(0.5, -Space.s // 2, 0, cellHeight),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
end

local function card(order: number, children: { Instance }): Frame
	return Style.panel({
		BackgroundColor3 = Colors.surface,
		LayoutOrder = order,
	}, { Style.padding(Space.m, Space.l), Style.list(Space.xs), table.unpack(children) })
end

local function garage(context: Context): Screen
	local frame = column()
	add(
		frame,
		1,
		Style.text(
			"body",
			"Your garage is where you tune and test drive your cars between Showdowns. "
				.. "Competition builds happen in the Showdown garage during a match, not here."
		)
	)
	local go = add(
		frame,
		2,
		Style.button("primary", {
			Name = "GoToGarage",
			Size = UDim2.new(1, 0, 0, Style.TOUCH_TARGET + 8),
			Text = "GO TO MY GARAGE",
		}, function()
			context.travel("Garage")
		end)
	)
	local cars = VehicleAccess.list()
	add(frame, 3, Style.text("overline", `READY TO DRIVE ({#cars})`))
	local grid = add(frame, 4, cardGrid(74))
	for index, definition in cars do
		card(index, {
			Style.text("heading", definition.displayName, { LayoutOrder = 1 }),
			Style.text("caption", string.upper(definition.category), { LayoutOrder = 2 }),
		}).Parent =
			grid
	end
	add(
		frame,
		5,
		Style.text(
			"caption",
			"Owned cars and saved builds arrive with player saves. For now every player starts with the cars above."
		)
	)
	return { title = Screens.TITLES.Garage, frame = frame, firstSelectable = go }
end

local function collection(): Screen
	local frame = column()
	add(
		frame,
		1,
		Style.text(
			"body",
			"Every car in Automotive Showdown. Locked cars open with Show Coins later."
		)
	)
	local definitions: { Types.VehicleDefinition } = {}
	for _, definition in VehicleConfig do
		table.insert(definitions, definition)
	end
	table.sort(definitions, function(a, b)
		local aUsable, bUsable = VehicleAccess.canUse(a), VehicleAccess.canUse(b)
		if aUsable ~= bUsable then
			return aUsable
		end
		return a.displayName < b.displayName
	end)
	local grid = add(frame, 2, cardGrid(96))
	for index, definition in definitions do
		local usable = VehicleAccess.canUse(definition)
		local unlock = definition.unlock
		local status = if usable
			then Style.tag("AVAILABLE", Colors.success)
			elseif unlock.kind == "Purchase" then Style.tag(
				`LOCKED • LEVEL {unlock.minLevel}`,
				Colors.warning
			)
			else Style.tag("LOCKED", Colors.warning)
		status.LayoutOrder = 3
		card(index, {
			Style.text("heading", definition.displayName, { LayoutOrder = 1 }),
			Style.text("caption", string.upper(definition.category), { LayoutOrder = 2 }),
			status,
		}).Parent =
			grid
	end
	return { title = Screens.TITLES.Collection, frame = frame }
end

local function rankings(): Screen
	local frame = column()
	add(frame, 1, Style.tag("SEASON 1 • PRESEASON", Colors.accentSoft))
	add(
		frame,
		2,
		Style.emptyState(
			"Global rankings",
			"No ranked Showdowns have been played yet. Rankings fill in once matches award results."
		)
	)
	add(
		frame,
		3,
		Style.emptyState(
			"Season standings",
			"The first season starts when Showdowns and player saves are live. Your placements will show here."
		)
	)
	return { title = Screens.TITLES.Rankings, frame = frame }
end

local function store(): Screen
	local frame = column()
	add(frame, 1, Style.tag("COMING SOON", Colors.warning))
	add(
		frame,
		2,
		Style.emptyState(
			"The Store is not open yet",
			"Cosmetic items and cars will be sold here later. Nothing is for sale today, and no purchase will "
				.. "ever change how a Showdown is judged."
		)
	)
	return { title = Screens.TITLES.Store, frame = frame }
end

local function party(): Screen
	local frame = column()
	add(
		frame,
		1,
		Style.text(
			"body",
			"Players in your Roblox party queue together and are kept in the same match whenever it has room."
		)
	)
	add(frame, 2, Style.text("overline", "YOUR PARTY IN THIS SERVER"))
	local members = add(
		frame,
		3,
		Style.create("Frame", {
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0),
		}, { Style.list(Space.s) })
	)
	local status = add(frame, 5, Style.text("caption", ""))
	local invite = add(
		frame,
		4,
		Style.button("secondary", {
			Size = UDim2.new(1, 0, 0, Style.TOUCH_TARGET),
			Text = "INVITE FRIENDS",
		}, function()
			local player = Players.LocalPlayer
			task.spawn(function()
				local ok, canInvite =
					pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
				if ok and canInvite then
					SocialService:PromptGameInvite(player)
					status.Text = ""
				else
					status.Text = "Invites are not available on this account or device right now."
				end
			end)
		end)
	)

	local function refresh()
		for _, child in members:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local me = Players.LocalPlayer
		local partyId = me.PartyId
		local list: { Player } = {}
		for _, player in Players:GetPlayers() do
			if player == me or (partyId ~= "" and player.PartyId == partyId) then
				table.insert(list, player)
			end
		end
		for index, player in list do
			local row = Style.panel({
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = Colors.surface,
				LayoutOrder = index,
				Size = UDim2.fromScale(1, 0),
			}, {
				Style.padding(Space.m, Space.l),
				Style.text("heading", player.DisplayName, { AutomaticSize = Enum.AutomaticSize.Y }),
			})
			if player == me then
				local tag = Style.tag("YOU", Colors.accentSoft)
				tag.AnchorPoint = Vector2.new(1, 0.5)
				tag.Position = UDim2.fromScale(1, 0.5)
				tag.Parent = row
			end
			row.Parent = members
		end
		if partyId == "" then
			local note =
				Style.text("caption", "You are not in a Roblox party. You will queue on your own.")
			note.LayoutOrder = #list + 1
			note.Parent = members
		end
	end

	return {
		title = Screens.TITLES.Party,
		frame = frame,
		refresh = refresh,
		firstSelectable = invite,
	}
end

local function events(): Screen
	local frame = column()
	add(
		frame,
		1,
		Style.text(
			"body",
			"Each Showdown draws one of these themes at random. Timed events with their own rewards come later."
		)
	)
	add(frame, 2, Style.text("overline", "THEMES IN ROTATION"))
	local themes: { Types.ThemeDefinition } = {}
	for _, theme in ThemeConfig do
		table.insert(themes, theme)
	end
	table.sort(themes, function(a, b)
		return a.displayName < b.displayName
	end)
	for index, theme in themes do
		local minutes = math.floor(theme.customizationSeconds / 60 + 0.5)
		add(
			frame,
			2 + index,
			Style.panel({
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = Colors.surface,
				Size = UDim2.fromScale(1, 0),
			}, {
				Style.padding(Space.m, Space.l),
				Style.list(Space.xs),
				Style.text("heading", theme.displayName, { LayoutOrder = 1 }),
				Style.text("body", theme.description, { LayoutOrder = 2 }),
				Style.text("caption", `{minutes} minute build`, { LayoutOrder = 3 }),
			})
		)
	end
	return { title = Screens.TITLES.Events, frame = frame }
end

-- A row with a label, a note and an on/off switch.
local function toggleRow(
	title: string,
	note: string,
	get: () -> boolean,
	set: (boolean) -> ()
): (Frame, TextButton)
	local switch: TextButton
	local function paint()
		local on = get()
		switch.Text = if on then "ON" else "OFF"
		switch.BackgroundColor3 = if on then Colors.accent else Colors.raised
		switch.TextColor3 = if on then Colors.onAccent else Colors.mutedText
	end
	switch = Style.button("secondary", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(84, 40),
		TextSize = 15,
	}, function()
		set(not get())
		paint()
	end)
	local row = Style.panel({
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Colors.surface,
		Size = UDim2.fromScale(1, 0),
	}, {
		Style.padding(Space.m, Space.l),
		Style.create("Frame", {
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -100, 0, 0),
		}, {
			Style.list(Space.xs),
			Style.text("heading", title, { LayoutOrder = 1 }),
			Style.text("caption", note, { LayoutOrder = 2 }),
		}),
		switch,
	})
	paint()
	-- The switch keeps the hover colour otherwise.
	switch.MouseLeave:Connect(function()
		task.defer(paint)
	end)
	return row, switch
end

local function settings(context: Context): Screen
	local frame = column()
	local motionRow, motionSwitch = toggleRow(
		"Reduce motion",
		"Holds the menu camera still and stops the display turntable.",
		function()
			return context.settings.reduceMotion
		end,
		function(value)
			context.settings.reduceMotion = value
			context.onSettingsChanged()
		end
	)
	add(frame, 1, motionRow)
	local soundRow = toggleRow(
		"Interface sounds",
		"Sound cues are wired in, but the sounds themselves are not made yet, so this is silent for now.",
		function()
			return context.settings.interfaceSounds
		end,
		function(value)
			context.settings.interfaceSounds = value
			context.onSettingsChanged()
		end
	)
	add(frame, 2, soundRow)
	add(
		frame,
		3,
		Style.text(
			"caption",
			"Settings last until you leave this server. Saving them comes with player saves."
		)
	)
	return { title = Screens.TITLES.Settings, frame = frame, firstSelectable = motionSwitch }
end

function Screens.build(name: string, context: Context): Screen
	if name == "Garage" then
		return garage(context)
	elseif name == "Collection" then
		return collection()
	elseif name == "Rankings" then
		return rankings()
	elseif name == "Store" then
		return store()
	elseif name == "Party" then
		return party()
	elseif name == "Events" then
		return events()
	elseif name == "Settings" then
		return settings(context)
	end
	error(`Unknown lobby screen {name}`)
end

return Screens
