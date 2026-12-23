--[[
	Runs the lobby on this client: the main menu over the showroom, the menu camera, the turning
	display platform, the matchmaking panel, the arena terminal and travel between the showroom and
	the garage.

	Where the player stands decides what they see. In the showroom the menu is the way around and
	garage customization is blocked; in the garage everything works as before, with a button back.
	The server owns every decision: this controller only asks (JoinQueue, LeaveQueue, Travel) and
	draws the answers.

	If the place has no showroom, nothing here runs and players use the garage as before.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterControls = require("./CharacterControls")
local Constants = require(ReplicatedStorage.Shared.Constants)
local CustomizationController = require("./CustomizationController")
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MainMenu = require("../UI/Lobby/MainMenu")
local MatchmakingController = require("./MatchmakingController")
local MatchmakingPanel = require("../UI/Lobby/MatchmakingPanel")
local RemoteClient = require("../Network/RemoteClient")
local Screens = require("../UI/Lobby/Screens")
local Style = require("../UI/Lobby/Style")
local Types = require(ReplicatedStorage.Shared.Types)
local UiSounds = require("../UI/UiSounds")
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)

local SHOWROOM_TIMEOUT = 30
local FEATURED_CAR_TIMEOUT = 20
local LOCATION_SECONDS = 0.25
local MENU_FIELD_OF_VIEW = 37
local FADE_SECONDS = 0.25
local MESSAGE_SECONDS = 3.5
-- High enough to read the gamepad's B button before the garage's close action does.
local BACK_PRIORITY = Enum.ContextActionPriority.High.Value

local TRAVEL_MESSAGES: { [string]: string } = {
	InVehicle = "Leave your car first.",
	NoCharacter = "Wait until your character has loaded.",
	Unavailable = "That area is not available right now.",
	RateLimited = "One moment, then try again.",
}

type Location = "Showroom" | "Elsewhere" | "Unknown"

local settings: Screens.Settings = { reduceMotion = false, interfaceSounds = true }

local showroom: Model
local menu: MainMenu.MainMenu
local panel: MatchmakingPanel.MatchmakingPanel
local location: Location = "Unknown"
local isMenuOpen = false
local isTravelling = false
local savedFieldOfView: number? = nil

-- Small controls shown outside the menu.
local menuButton: TextButton
local showroomButton: TextButton
local queuePill: TextButton
local message: TextLabel
local fade: Frame

local inRound = false
local LobbyController = {}

local function showMessage(text: string)
	message.Text = text
	message.Visible = true
	local shown = text
	task.delay(MESSAGE_SECONDS, function()
		if message.Text == shown then
			message.Visible = false
		end
	end)
end

local function refreshProfile()
	menu.setProfile(nil)
	task.spawn(function()
		local result = RemoteClient.invoke("GetProfile")
		if result.ok then
			menu.setProfile(result.value :: Types.PlayerProfile)
		else
			menu.setProfile(nil, "Profile unavailable")
		end
	end)
end

-- Menu camera ----------------------------------------------------------------------------------

local Stage = require("./ShowroomStage")
local restoreSightline: (() -> ())? = nil
local CAMERA_BINDING = "LobbyMenuCamera"

local function startMenuCamera()
	local marker = showroom:FindFirstChild("MenuCamera")
	local camera = Workspace.CurrentCamera
	if not marker or not marker:IsA("BasePart") or not camera then
		return
	end
	restoreSightline = Stage.clearSightline()
	local base = marker.CFrame
	camera.Focus = base * CFrame.new(0, 0, -24)
	savedFieldOfView = savedFieldOfView or camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	local function fit()
		local size = camera.ViewportSize
		camera.FieldOfView = math.clamp(
			math.deg(
				2
					* math.atan(
						math.tan(math.rad(MENU_FIELD_OF_VIEW / 2))
							* 1.86
							* size.Y
							/ math.max(size.X, 1)
					)
			),
			32,
			95
		)
	end
	fit()
	camera.CFrame = base
	local started = os.clock()
	RunService:UnbindFromRenderStep(CAMERA_BINDING)
	RunService:BindToRenderStep(CAMERA_BINDING, Enum.RenderPriority.Camera.Value + 1, function()
		fit()
		if settings.reduceMotion then
			camera.CFrame = base
			return
		end
		-- A slow sway, so the scene feels alive without pulling attention from the menu.
		local t = os.clock() - started
		camera.CFrame = base
			* CFrame.new(math.sin(t * 0.11) * 1.2, math.sin(t * 0.07) * 0.35, 0)
			* CFrame.Angles(0, math.sin(t * 0.11) * 0.03, 0)
	end)
end

local function stopMenuCamera()
	if restoreSightline then
		restoreSightline()
		restoreSightline = nil
	end
	RunService:UnbindFromRenderStep(CAMERA_BINDING)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	if savedFieldOfView then
		camera.FieldOfView = savedFieldOfView
		savedFieldOfView = nil
	end
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

-- Display platform -----------------------------------------------------------------------------

-- Turns the featured car and its turntable on this client only. Both are anchored and the
-- server never moves them, so nothing fights over them.
local function startTurntable()
	local display = showroom:FindFirstChild("Display")
	local turntable = display and display:FindFirstChild("Turntable")
	if not display or not turntable or not turntable:IsA("BasePart") then
		return
	end
	local car = display:WaitForChild("FeaturedCar", FEATURED_CAR_TIMEOUT)
	local axis = CFrame.new(turntable.Position)
	local tableOffset = axis:ToObjectSpace(turntable.CFrame)
	local carOffset = if car and car:IsA("Model") then axis:ToObjectSpace(car:GetPivot()) else nil
	local speed = math.rad(GameConfig.lobby.turntableDegreesPerSecond)
	local angle = math.rad(-35)
	if carOffset and car and car:IsA("Model") then
		Stage.ground(car)
		car:PivotTo(axis * CFrame.Angles(0, angle, 0) * carOffset)
	end
	RunService.Heartbeat:Connect(function(deltaTime)
		if settings.reduceMotion or location ~= "Showroom" then
			return
		end
		angle = (angle - speed * deltaTime) % (math.pi * 2)
		local turned = axis * CFrame.Angles(0, angle, 0)
		turntable.CFrame = turned * tableOffset
		if carOffset and car and car.Parent then
			(car :: Model):PivotTo(turned * carOffset)
		end
	end)
end

-- Menu -----------------------------------------------------------------------------------------

local function refreshHud()
	local view = MatchmakingController.getView()
	-- Hidden during a trip, because a press then would be ignored.
	menuButton.Visible = not inRound
		and location == "Showroom"
		and not isMenuOpen
		and not isTravelling
	showroomButton.Visible = not inRound and location == "Elsewhere" and not isTravelling
	queuePill.Visible = not inRound
		and view.status ~= "Idle"
		and not isMenuOpen
		and not panel.isOpen()
end

local function openMenu()
	if inRound or isMenuOpen then
		return
	end
	isMenuOpen = true
	menu.setVisible(true)
	CharacterControls.setEnabled(false)
	startMenuCamera()
	menu.focus()
	refreshHud()
end

local function closeMenu()
	if not isMenuOpen then
		return
	end
	isMenuOpen = false
	menu.setVisible(false)
	CharacterControls.setEnabled(true)
	stopMenuCamera()
	refreshHud()
end

local function openMatchmaking(source: Types.QueueSource)
	if inRound then
		return
	end
	panel.open(source)
	refreshHud()
end

local function travel(destination: Types.LobbyDestination)
	if isTravelling then
		return
	end
	isTravelling = true
	panel.close()
	refreshHud()
	fade.Visible = true
	Style.tween(fade, TweenInfo.new(FADE_SECONDS), { BackgroundTransparency = 0 })
	task.wait(FADE_SECONDS)
	local result = RemoteClient.invoke("Travel", destination)
	if result.ok then
		-- Let the location check see the new place before the screen clears.
		task.wait(LOCATION_SECONDS * 2)
		local camera = Workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		if destination == "Garage" and camera and character then
			local facing = character:GetPivot()
			camera.CFrame = CFrame.lookAt(
				facing.Position - facing.LookVector * 12 + Vector3.yAxis * 4,
				facing.Position + Vector3.yAxis * 1.6
			)
		end
	else
		showMessage(TRAVEL_MESSAGES[result.error] or "Could not travel there. Please try again.")
	end
	local tween = Style.tween(fade, TweenInfo.new(FADE_SECONDS), { BackgroundTransparency = 1 })
	tween.Completed:Wait()
	fade.Visible = false
	isTravelling = false
	refreshHud()
end

-- Where the player is --------------------------------------------------------------------------

local function readLocation(): Location
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local bounds = showroom:FindFirstChild("Bounds")
	if not root or not root:IsA("BasePart") or not bounds or not bounds:IsA("BasePart") then
		return "Unknown"
	end
	local localPoint = bounds.CFrame:PointToObjectSpace(root.Position)
	local half = bounds.Size / 2
	local inside = math.abs(localPoint.X) <= half.X
		and math.abs(localPoint.Y) <= half.Y
		and math.abs(localPoint.Z) <= half.Z
	return if inside then "Showroom" else "Elsewhere"
end

local function setLocation(newLocation: Location)
	if inRound or newLocation == location or newLocation == "Unknown" then
		return
	end
	location = newLocation
	if location == "Showroom" then
		CustomizationController.setBlocked(true, "Lobby")
		menu.open("Home")
		openMenu()
	else
		CustomizationController.setBlocked(false, "Lobby")
		closeMenu()
	end
	refreshHud()
end

-- Input ----------------------------------------------------------------------------------------

local function bindInput()
	ContextActionService:BindAction("LobbyMenu", function(_, state)
		if state ~= Enum.UserInputState.Begin or location ~= "Showroom" or panel.isOpen() then
			return Enum.ContextActionResult.Pass
		end
		if isMenuOpen then
			closeMenu()
		else
			openMenu()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.M, Enum.KeyCode.DPadUp)

	ContextActionService:BindActionAtPriority("LobbyBack", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if panel.isOpen() then
			panel.close()
			menu.focus()
			refreshHud()
			return Enum.ContextActionResult.Sink
		end
		if isMenuOpen and menu.back() then
			UiSounds.play("Back")
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, BACK_PRIORITY, Enum.KeyCode.ButtonB)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if not prompt:IsDescendantOf(showroom) then
			return
		end
		local action = prompt:GetAttribute("LobbyAction")
		if action == "Matchmaking" then
			openMatchmaking("Terminal")
		elseif action == "Garage" then
			task.spawn(function()
				travel("Garage")
			end)
		end
	end)
end

-- Building -------------------------------------------------------------------------------------

local function makeScreen(name: string, order: number, fullBleed: boolean): ScreenGui
	return Style.create("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		IgnoreGuiInset = fullBleed,
		ResetOnSpawn = false,
		ScreenInsets = if fullBleed
			then Enum.ScreenInsets.None
			else Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
end

local function buildOverlay(): Frame
	local screen = makeScreen("LobbyOverlay", 6, false)
	local canvas = Style.canvas(screen, function() end)

	menuButton = Style.button("secondary", {
		Name = "MenuButton",
		Position = UDim2.fromOffset(Style.Space.xl, Style.Space.l),
		Size = UDim2.fromOffset(150, Style.TOUCH_TARGET),
		Text = "MENU  [M]",
		TextSize = 15,
		Visible = false,
		Parent = canvas,
	}, openMenu)
	showroomButton = Style.button("secondary", {
		Name = "ShowroomButton",
		Position = UDim2.fromOffset(Style.Space.xl, Style.Space.l),
		Size = UDim2.fromOffset(190, Style.TOUCH_TARGET),
		Text = "BACK TO SHOWROOM",
		TextSize = 15,
		Visible = false,
		Parent = canvas,
	}, function()
		task.spawn(function()
			travel("Showroom")
		end)
	end)
	queuePill = Style.button("primary", {
		Name = "QueuePill",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, Style.Space.l),
		Size = UDim2.fromOffset(260, 40),
		Text = "IN QUEUE",
		TextSize = 15,
		Visible = false,
		Parent = canvas,
	}, function()
		openMatchmaking("QuickPlay")
	end)
	message = Style.text("body", "", {
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Style.Colors.panel,
		BackgroundTransparency = 0.05,
		Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.new(),
		TextColor3 = Style.Colors.text,
		TextWrapped = false,
		Visible = false,
		ZIndex = 20,
		Parent = canvas,
	})
	Style.corner(Style.Radius.medium).Parent = message
	Style.padding(Style.Space.s, Style.Space.l).Parent = message
	return canvas
end

local function buildFade()
	local screen = makeScreen("LobbyFade", 20, true)
	fade = Style.create("Frame", {
		Name = "Fade",
		BackgroundColor3 = Style.Colors.background,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = screen,
	})
end

local function onQueueChanged(
	previous: string,
	previousProblem: string?,
	view: MatchmakingController.View
)
	if view.status ~= previous then
		if view.status == "Queued" then
			UiSounds.play("QueueJoined")
		elseif view.status == "MatchFound" then
			UiSounds.play("MatchFound")
			openMatchmaking("QuickPlay")
		elseif previous == "Queued" then
			UiSounds.play("QueueLeft")
		end
		if previous == "MatchFound" then
			refreshProfile()
		end
	end
	if view.problem and view.problem ~= previousProblem then
		UiSounds.play("Error")
	end
end

function LobbyController.start()
	local found = Workspace:WaitForChild(Constants.SHOWROOM_NAME, SHOWROOM_TIMEOUT)
	if not found or not found:IsA("Model") then
		warn("[LobbyController] There is no showroom; the lobby menu is off")
		return
	end
	showroom = found

	buildFade()
	local menuScreen = makeScreen("LobbyMenu", 5, false)
	local context: Screens.Context = {
		travel = function(destination)
			task.spawn(travel, destination)
		end,
		settings = settings,
		onSettingsChanged = function()
			Players.LocalPlayer:SetAttribute("ReduceMotion", settings.reduceMotion)
			UiSounds.setVolume(if settings.interfaceSounds then 1 else 0)
		end,
	}
	menu = MainMenu.new(menuScreen, context, {
		onPlay = function()
			openMatchmaking("QuickPlay")
		end,
		onExplore = closeMenu,
	})
	menu.setVisible(false)

	local featured = VehicleConfig[GameConfig.lobby.featuredVehicleId]
	if featured then
		local starter = if featured.unlock.kind == "Starter"
			then "STARTER CAR"
			else "SHOWROOM EXCLUSIVE"
		menu.setFeatured(featured.displayName, `{string.upper(featured.category)}  •  {starter}`)
	end

	local overlay = buildOverlay()
	panel = MatchmakingPanel.new(overlay, {
		join = function(source)
			task.spawn(MatchmakingController.join, source)
		end,
		leave = function()
			task.spawn(MatchmakingController.leave)
		end,
		onClosed = function()
			MatchmakingController.clearProblem()
			menu.focus()
			refreshHud()
		end,
	})

	MatchmakingController.start()
	local previousStatus = "Idle"
	local previousProblem: string? = nil
	MatchmakingController.observe(function(view)
		menu.setQueue(view)
		panel.render(view)
		queuePill.Text = if view.status == "MatchFound"
			then "MATCH FOUND"
			else `IN QUEUE  •  {view.queued} / {view.maxPlayers}`
		onQueueChanged(previousStatus, previousProblem, view)
		previousStatus = view.status
		previousProblem = view.problem
		refreshHud()
	end)

	refreshProfile()
	bindInput()
	require("./RoundController").start(
		makeScreen("Showdown", 12, false),
		function(active)
			inRound = active
			if active then
				panel.close()
				closeMenu()
				CustomizationController.setBlocked(false, "Lobby")
			else
				location = "Unknown"
				setLocation(readLocation())
			end
			refreshHud()
		end,
		settings,
		function()
			return location == "Showroom" and not isTravelling and not panel.isOpen()
		end
	)
	task.spawn(startTurntable)
	task.spawn(function()
		while true do
			setLocation(readLocation())
			task.wait(LOCATION_SECONDS)
		end
	end)
end

return LobbyController
