--[[
	The lobby's main menu, drawn over the showroom: brand top left, the player's profile top right,
	navigation down the left side (along the bottom on narrow screens), the featured car and the
	Play Showdown button at the bottom centre, and a content panel for the secondary screens.

	It only draws. LobbyController feeds it the profile and queue state and handles its callbacks.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Screens = require("./Screens")
local Style = require("./Style")
local Types = require(ReplicatedStorage.Shared.Types)
local UiSounds = require("../UiSounds")

local Colors = Style.Colors
local Space = Style.Space

-- Below this many design units wide, navigation moves to a row along the bottom.
local COMPACT_WIDTH = 1000
local TOP = 112
-- On compact screens an open screen covers the brand and profile card: a phone has too little
-- height to keep them in view as well.
local COMPACT_TOP = 12
local RAIL_WIDTH = 212
local NAV_HEIGHT = 44
local PANEL_MAX_WIDTH = 780
local PLAY_HEIGHT = 82
-- Short screens need the room for the car.
local PLAY_HEIGHT_COMPACT = 64
local SLIDE = 28

local NAV_ITEMS = { "Home", "Garage", "Collection", "Rankings", "Store", "Party", "Events" }

export type QueueView = {
	status: "Idle" | "Queued" | "MatchFound",
	queued: number,
	maxPlayers: number,
}

export type Callbacks = {
	onPlay: () -> (),
	onExplore: () -> (),
}

export type MainMenu = {
	canvas: Frame,
	setVisible: (visible: boolean) -> (),
	isVisible: () -> boolean,
	-- nil while loading. `problem` replaces the numbers when the profile could not load.
	setProfile: (profile: Types.PlayerProfile?, problem: string?) -> (),
	setFeatured: (name: string, detail: string) -> (),
	setQueue: (view: QueueView) -> (),
	open: (name: string) -> (),
	-- Goes back one step. False when already home.
	back: () -> boolean,
	-- Puts a gamepad's selection on the most useful control.
	focus: () -> (),
	current: () -> string,
}

local MainMenu = {}

local function formatNumber(value: number): string
	local text = tostring(math.floor(value))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

local function brand(parent: Instance): Frame
	return Style.create("Frame", {
		Name = "Brand",
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(Space.xl, Space.l),
		Parent = parent,
	}, {
		Style.list(2),
		Style.text("overline", "AUTOMOTIVE", {
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = 1,
			Size = UDim2.new(),
			TextSize = 13,
		}),
		Style.text("display", "SHOWDOWN", {
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = 2,
			Size = UDim2.new(),
		}),
		Style.create("Frame", {
			BackgroundColor3 = Colors.accent,
			BorderSizePixel = 0,
			LayoutOrder = 3,
			Size = UDim2.fromOffset(56, 3),
		}),
	})
end

type ProfileChip = { frame: Frame, set: (Types.PlayerProfile?, string?) -> () }

local function profileChip(parent: Instance): ProfileChip
	local player = Players.LocalPlayer
	local avatar = Style.create("ImageLabel", {
		BackgroundColor3 = Colors.raised,
		Position = UDim2.fromOffset(Space.m, Space.m),
		Size = UDim2.fromOffset(48, 48),
	}, { Style.corner(24), Style.stroke(Colors.accent, 2, 0.2) })
	task.spawn(function()
		local ok, image = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			player.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size100x100
		)
		if ok then
			avatar.Image = image
		end
	end)

	local level = Style.text("caption", "Loading profile…", { LayoutOrder = 2, TextSize = 12 })
	local bar = Style.progressBar(4)
	bar.frame.LayoutOrder = 3
	local coins = Style.text("heading", "—", {
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Right,
		LayoutOrder = 1,
	})
	-- Beside the card rather than under it, where the content panel would cover it.
	local saved = Style.tag("NOT SAVED YET", Colors.warning)
	saved.AnchorPoint = Vector2.new(1, 0.5)
	saved.Position = UDim2.new(0, -Space.s, 0.5, 0)
	saved.Visible = false

	local frame = Style.panel({
		Name = "Profile",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(360, 72),
		Parent = parent,
	}, {
		avatar,
		Style.create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(72, Space.m),
			Size = UDim2.new(1, -72 - 110, 1, -Space.m * 2),
		}, {
			Style.list(3),
			Style.text("heading", player.DisplayName, {
				AutomaticSize = Enum.AutomaticSize.None,
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 20),
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
			}),
			level,
			bar.frame,
		}),
		Style.create("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Position = UDim2.new(1, -Space.m, 0, Space.m),
			Size = UDim2.new(0, 96, 1, -Space.m * 2),
		}, {
			Style.list(2),
			coins,
			Style.text("overline", "SHOW COINS", {
				LayoutOrder = 2,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		}),
		saved,
	})

	return {
		frame = frame,
		set = function(profile, problem)
			if problem then
				level.Text = problem
				coins.Text = "—"
				bar.set(0)
				saved.Visible = false
				return
			end
			if not profile then
				level.Text = "Loading profile…"
				return
			end
			level.Text = `LEVEL {profile.level}  •  {string.upper(profile.rank)}`
			coins.Text = formatNumber(profile.showCoins)
			bar.set(
				if profile.experienceToNext > 0
					then profile.experience / profile.experienceToNext
					else 0
			)
			saved.Visible = not profile.isSaved
		end,
	}
end

function MainMenu.new(screen: ScreenGui, context: Screens.Context, callbacks: Callbacks): MainMenu
	local currentName = "Home"
	local isCompact = false
	local canvasSize = Vector2.new(1280, 720)
	local built: { [string]: Screens.Screen } = {}
	local navButtons: { [string]: TextButton } = {}
	local panelTween: Tween? = nil
	local homeTween: Tween? = nil

	local layoutChildren: () -> ()
	local menu: MainMenu
	local canvas = Style.canvas(screen, function(size)
		canvasSize = size
		isCompact = size.X < COMPACT_WIDTH
		layoutChildren()
	end)

	-- Keep navigation legible against the moving light strips.
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = Color3.fromRGB(4, 8, 17)
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = canvas
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.18, 0.6),
		NumberSequenceKeypoint.new(0.32, 1),
		NumberSequenceKeypoint.new(0.76, 1),
		NumberSequenceKeypoint.new(1, 0.5),
	})
	gradient.Parent = shade
	brand(canvas)
	local profile = profileChip(canvas)

	local settingsButton = Style.button("ghost", {
		Name = "SettingsButton",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(Style.TOUCH_TARGET, 72),
		Text = "",
		Parent = canvas,
	}, function()
		menu.open(if menu.current() == "Settings" then "Home" else "Settings")
	end)
	Style.create("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png",
		ImageColor3 = Colors.text,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		Parent = settingsButton,
	})

	-- Navigation: a rail on wide screens, a scrolling row on narrow ones.
	local navList: UIListLayout = Style.list(6) :: any
	local nav = Style.create("ScrollingFrame", {
		Name = "Navigation",
		AutomaticCanvasSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 0,
		Selectable = false,
		Parent = canvas,
	}, { navList })

	local explore = Style.button("ghost", {
		Name = "Explore",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 0.2,
		Text = "EXPLORE LOBBY",
		TextSize = 15,
		Parent = canvas,
	}, callbacks.onExplore)

	-- Featured car and Play Showdown.
	local matchmaking = GameConfig.matchmaking
	local featuredName = Style.text("title", "", {
		LayoutOrder = 2,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local featuredDetail = Style.text("caption", "", {
		LayoutOrder = 3,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local play = Style.button("primary", {
		Name = "PlayShowdown",
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, PLAY_HEIGHT),
		Text = "",
	}, function()
		callbacks.onPlay()
	end)
	Style.create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = play,
	}, {
		Style.create("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		Style.text("title", "PLAY SHOWDOWN", {
			LayoutOrder = 1,
			TextColor3 = Colors.onAccent,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
		Style.text(
			"caption",
			`QUICK PLAY  •  {if game:GetService("RunService"):IsStudio()
				then 2
				else matchmaking.minPlayers}–{matchmaking.maxPlayers} COMPETITORS`,
			{
				Font = Style.Fonts.strong,
				LayoutOrder = 2,
				TextColor3 = Colors.onAccent,
				TextXAlignment = Enum.TextXAlignment.Center,
			}
		),
	})
	local queueLine = Style.text("caption", "", {
		Font = Style.Fonts.strong,
		LayoutOrder = 5,
		TextColor3 = Colors.accentSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	local home = Style.create("CanvasGroup", {
		Name = "Home",
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(400, 0),
		Parent = canvas,
	}, {
		Style.list(Space.s),
		Style.text("overline", "FEATURED VEHICLE", {
			Name = "Overline",
			LayoutOrder = 1,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
		featuredName,
		featuredDetail,
		play,
		queueLine,
	})

	-- The content panel for every screen but Home.
	local title = Style.text("title", "", {
		AutomaticSize = Enum.AutomaticSize.None,
		Position = UDim2.fromOffset(112, 0),
		Size = UDim2.new(1, -112, 0, 40),
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	local backButton = Style.button("secondary", {
		Name = "Back",
		Size = UDim2.fromOffset(96, 40),
		Text = "‹  BACK",
		TextSize = 15,
	}, function()
		UiSounds.play("Back")
		menu.back()
	end)
	local body = Style.create("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 40 + Space.l),
		Size = UDim2.new(1, 0, 1, -(40 + Space.l)),
	})
	local panel = Style.create("CanvasGroup", {
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Colors.background,
		-- Opaque: bright signs in the showroom showed through even a slightly clear panel.
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		Parent = canvas,
	}, {
		Style.corner(Style.Radius.large),
		Style.stroke(Colors.stroke, 1, 0.3),
		Style.padding(Space.l, Space.xl),
		Style.create("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 40),
		}, { backButton :: Instance, title }),
		body,
	})

	local function panelPosition(offset: number): UDim2
		if isCompact then
			return UDim2.new(1, -Space.l + offset, 0, COMPACT_TOP)
		end
		return UDim2.new(1, -Space.xl + offset, 0, TOP)
	end

	function layoutChildren()
		local showDetails = canvasSize.Y >= 600
		featuredDetail.Visible = showDetails
		featuredName.Visible = showDetails or canvasSize.Y >= 510
		home.Overline.Visible = showDetails
		local margin = if isCompact then Space.l else Space.xl
		profile.frame.Position = UDim2.new(1, -margin - Style.TOUCH_TARGET - Space.s, 0, Space.l)
		profile.frame.Size = UDim2.fromOffset(if isCompact then 300 else 360, 72)
		settingsButton.Position = UDim2.new(1, -margin, 0, Space.l)

		if isCompact then
			navList.FillDirection = Enum.FillDirection.Horizontal
			nav.AnchorPoint = Vector2.new(0, 1)
			nav.Position = UDim2.new(0, margin, 1, -Space.m)
			nav.Size = UDim2.new(1, -margin * 2 - 150 - Space.s, 0, NAV_HEIGHT)
			nav.ScrollingDirection = Enum.ScrollingDirection.X
			explore.AnchorPoint = Vector2.new(1, 1)
			explore.Position = UDim2.new(1, -margin, 1, -Space.m)
			explore.Size = UDim2.fromOffset(150, NAV_HEIGHT)
			home.Position = UDim2.new(0.5, 0, 1, -(NAV_HEIGHT + Space.m + Space.l))
			play.Size = UDim2.new(1, 0, 0, PLAY_HEIGHT_COMPACT)
			panel.Size =
				UDim2.new(1, -margin * 2, 1, -COMPACT_TOP - NAV_HEIGHT - Space.m * 2 - Space.s)
		else
			navList.FillDirection = Enum.FillDirection.Vertical
			nav.AnchorPoint = Vector2.new(0, 0)
			nav.Position = UDim2.fromOffset(margin, TOP)
			nav.Size = UDim2.new(0, RAIL_WIDTH, 1, -TOP - NAV_HEIGHT - Space.l * 2)
			nav.ScrollingDirection = Enum.ScrollingDirection.Y
			explore.AnchorPoint = Vector2.new(0, 1)
			explore.Position = UDim2.new(0, margin, 1, -Space.l)
			explore.Size = UDim2.fromOffset(RAIL_WIDTH, NAV_HEIGHT)
			home.Position = UDim2.new(0.5, 0, 1, -Space.l)
			play.Size = UDim2.new(1, 0, 0, PLAY_HEIGHT)
			-- As wide as it can be without covering the rail.
			local room = canvasSize.X - margin * 3 - RAIL_WIDTH
			panel.Size = UDim2.new(0, math.min(PANEL_MAX_WIDTH, room), 1, -TOP - Space.l)
		end
		for _, name in NAV_ITEMS do
			local button = navButtons[name]
			if button then
				button.Size = if isCompact
					then UDim2.fromOffset(if name == "Party" then 160 else 120, NAV_HEIGHT)
					else UDim2.new(1, 0, 0, NAV_HEIGHT)
				button.TextXAlignment = if isCompact
					then Enum.TextXAlignment.Center
					else Enum.TextXAlignment.Left
			end
		end
		if panel.Visible then
			panel.Position = panelPosition(0)
		end
	end

	local function paintNav()
		for name, button in navButtons do
			local active = name == currentName
			button.TextColor3 = if active then Colors.accentSoft else Colors.mutedText
			local marker = button:FindFirstChild("Active") :: Frame?
			if marker then
				marker.Visible = active
			end
		end
		settingsButton.BackgroundColor3 = if currentName == "Settings"
			then Colors.raised
			else Colors.surface
	end

	for index, name in NAV_ITEMS do
		local button = Style.button("ghost", {
			Name = name,
			BackgroundTransparency = 0.35,
			LayoutOrder = index,
			Text = string.upper(Screens.TITLES[name]),
			TextSize = 15,
			Parent = nav,
		}, function()
			menu.open(name)
		end)
		Style.padding(0, Space.l).Parent = button
		Style.create("Frame", {
			Name = "Active",
			BackgroundColor3 = Colors.accent,
			BorderSizePixel = 0,
			Position = UDim2.new(0, -Space.l, 0.2, 0),
			Size = UDim2.new(0, 3, 0.6, 0),
			Visible = false,
			Parent = button,
		})
		navButtons[name] = button
	end

	local function showPanel(screenInfo: Screens.Screen)
		for _, child in body:GetChildren() do
			child.Parent = nil
		end
		screenInfo.frame.Parent = body
		screenInfo.frame.CanvasPosition = Vector2.zero
		title.Text = string.upper(screenInfo.title)
		if screenInfo.refresh then
			screenInfo.refresh()
		end
		if panelTween then
			panelTween:Cancel()
		end
		panel.Visible = true
		panel.GroupTransparency = 1
		panel.Position = panelPosition(SLIDE)
		panelTween = Style.tween(panel, Style.Motion.medium, {
			GroupTransparency = 0,
			Position = panelPosition(0),
		})
	end

	local function hidePanel()
		if panelTween then
			panelTween:Cancel()
		end
		local tween = Style.tween(panel, Style.Motion.fast, {
			GroupTransparency = 1,
			Position = panelPosition(SLIDE),
		})
		panelTween = tween
		tween.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then
				panel.Visible = false
			end
		end)
	end

	local function setHomeVisible(visible: boolean)
		if homeTween then
			homeTween:Cancel()
		end
		if visible then
			home.Visible = true
		end
		local tween =
			Style.tween(home, Style.Motion.medium, { GroupTransparency = if visible then 0 else 1 })
		homeTween = tween
		if not visible then
			tween.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed then
					home.Visible = false
				end
			end)
		end
	end

	menu = {
		canvas = canvas,
		setVisible = function(visible)
			canvas.Visible = visible
			if
				not visible
				and GuiService.SelectedObject
				and GuiService.SelectedObject:IsDescendantOf(canvas)
			then
				GuiService.SelectedObject = nil
			end
		end,
		isVisible = function()
			return canvas.Visible
		end,
		setProfile = profile.set,
		setFeatured = function(name, detail)
			featuredName.Text = string.upper(name)
			featuredDetail.Text = detail
		end,
		setQueue = function(view)
			if view.status == "Queued" then
				queueLine.Text = `IN QUEUE  •  {view.queued} / {view.maxPlayers} PLAYERS`
				queueLine.Visible = true
			elseif view.status == "MatchFound" then
				queueLine.Text = "MATCH FOUND"
				queueLine.Visible = true
			else
				queueLine.Visible = false
			end
		end,
		open = function(name)
			if name == currentName then
				return
			end
			currentName = name
			paintNav()
			if name == "Home" then
				hidePanel()
				setHomeVisible(true)
			else
				local screenInfo = built[name]
				if not screenInfo then
					screenInfo = Screens.build(name, context)
					built[name] = screenInfo
				end
				setHomeVisible(false)
				showPanel(screenInfo)
			end
			menu.focus()
		end,
		back = function()
			if currentName == "Home" then
				return false
			end
			menu.open("Home")
			return true
		end,
		focus = function()
			if
				not canvas.Visible
				or UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
			then
				return
			end
			if currentName == "Home" then
				GuiService.SelectedObject = play
			else
				GuiService.SelectedObject = built[currentName].firstSelectable or backButton
			end
		end,
		current = function()
			return currentName
		end,
	}

	paintNav()
	layoutChildren()
	return menu
end

return MainMenu
