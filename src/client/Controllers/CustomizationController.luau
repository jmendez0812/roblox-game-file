--[[
	Runs the customization session: getting a car, previewing a build on this screen,
	and asking the server to make it real.

	`draft` is what the player sees. `confirmed` is what the server has accepted. Anything
	not confirmed is undone when the session ends or the server refuses it.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Constants = require(ReplicatedStorage.Shared.Constants)
local BuildRules = require(ReplicatedStorage.Shared.Vehicles.BuildRules)
local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleAccess = require(ReplicatedStorage.Shared.Vehicles.VehicleAccess)
local VehicleAppearance = require(ReplicatedStorage.Shared.Vehicles.VehicleAppearance)
local CameraController = require("./CameraController")
local CharacterControls = require("./CharacterControls")
local CarMarker = require("../UI/CarMarker")
local CustomizationPanel = require("../UI/CustomizationPanel")
local Elements = require("../UI/Elements")
local Hud = require("../UI/Hud")
local RemoteClient = require("../Network/RemoteClient")
local VehicleController = require("./VehicleController")

-- The garage's prompts, which its server script passes on to the player who used one.
local GARAGE_REMOTE = "GarageAction"
local GARAGE_REMOTE_TIMEOUT = 30
local CUSTOMIZE_PROMPT = "Customize Car"
local NOTICE_SECONDS = 3
-- The player can see their car without help from closer than this.
local MARKER_DISTANCE = 30
local ACTION_REFRESH_SECONDS = 1

-- Where the camera looks from on each tab, in degrees from the nose.
local DEFAULT_VIEW = -35
local TAB_VIEWS: { [string]: number } = {
	Wheels = -65,
	FrontBumper = -25,
	RearBumper = -155,
	SideSkirts = -80,
	Hood = -20,
	Spoiler = -145,
	Suspension = -75,
}

local ERROR_MESSAGES: { [string]: string } = {
	RateLimited = "Too many changes at once. Try again in a moment.",
	NoFreeBay = "Every garage bay is taken right now.",
	NoVehicle = "Your car is no longer in the garage.",
	VehicleInUse = "Get out of your car first.",
	NetworkError = "Connection problem. Please try again.",
	RemoteUnavailable = "Connection problem. Please try again.",
}
local FALLBACK_ERROR = "Something went wrong. Please try again."

type Session = {
	model: Model,
	confirmed: Types.VehicleBuild,
	draft: Types.VehicleBuild,
	isPending: boolean,
	message: string,
	isError: boolean,
	diedConnection: RBXScriptConnection?,
}

local session: Session? = nil
local isSpawning = false
local isConfirming = false
-- True while driving or in the showroom, when the car cannot be customized.
local isBlocked = false
local blockReasons: { [string]: boolean } = {}
local choices = VehicleAccess.list()
local selected = choices[1]
local marker: CarMarker.CarMarker
local hud: Hud.Hud
local panel: CustomizationPanel.CustomizationPanel

local Tablet = require("../UI/WorkshopTablet")
local tablet: any = nil
local function available(): boolean
	return not isBlocked
		and not session
		and not Players.LocalPlayer:GetAttribute("MatchId")
		and workspace:FindFirstChild("Garage") ~= nil
end
local ShopRun = require("./ShopRun")
local CustomizationController = {}

local function render(active: Session)
	local isChanged = not BuildRules.same(active.draft, active.confirmed)
	panel.render({
		build = active.draft,
		isChanged = isChanged,
		isPending = active.isPending,
		message = if active.message == "" and isChanged
			then (if Players.LocalPlayer:GetAttribute("MatchId")
				then "Preview only until you confirm"
				else "Collect parts or confirm instantly")
			else active.message,
		isError = active.isError,
	})
end

local function setDraft(build: Types.VehicleBuild)
	local active = session
	if not active or active.isPending then
		return
	end
	active.draft = build
	active.message = ""
	active.isError = false
	VehicleAppearance.preview(active.model, build)
	render(active)
end

-- Copies the draft so that editing it can never change the confirmed build.
local function editDraft(edit: (build: Types.VehicleBuild) -> ())
	local active = session
	if active then
		local build = table.clone(active.draft)
		build.paint = table.clone(build.paint)
		build.parts = table.clone(build.parts)
		edit(build)
		setDraft(build)
	end
end

local function closeSession()
	local active = session
	if not active then
		return
	end
	session = nil

	if active.diedConnection then
		active.diedConnection:Disconnect()
	end
	VehicleAppearance.preview(active.model, active.confirmed)
	VehicleController.setOthersHidden(false)
	panel.close()
	CameraController.release()
	CharacterControls.setEnabled(true)
	ProximityPromptService.Enabled = true
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	hud.setVisible(not isBlocked)
end

local function openSession(model: Model)
	local definition = VehicleAppearance.getDefinition(model)
	local build = VehicleAppearance.read(model)
	-- Until the server answers, the car may not show the build it is about to have.
	if session or isConfirming or not definition or not build then
		return
	end

	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local active: Session = {
		model = model,
		confirmed = build,
		draft = build,
		isPending = false,
		message = "",
		isError = false,
		diedConnection = humanoid.Died:Connect(closeSession),
	}
	session = active
	if tablet then
		tablet.update(false, "", nil, "")
	end

	hud.setMessage("")
	hud.setVisible(false)
	CharacterControls.setEnabled(false)
	-- Otherwise E would put the player in the driver's seat.
	ProximityPromptService.Enabled = false
	-- The player list would cover the panel and its close button.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	VehicleController.setOthersHidden(true)
	CameraController.focus(model)
	panel.open(definition)
	render(active)
end

local function confirm()
	local active = session
	if not active or active.isPending or BuildRules.same(active.draft, active.confirmed) then
		return
	end

	active.isPending = true
	isConfirming = true
	active.message = ""
	render(active)

	local result = RemoteClient.invoke("SetBuild", {
		matchId = Players.LocalPlayer:GetAttribute("MatchId"),
		paint = active.draft.paint,
		parts = active.draft.parts,
		suspension = active.draft.suspension,
	})

	active.isPending = false
	isConfirming = false
	if result.ok then
		active.confirmed = result.value
		active.message = "Changes applied"
		active.isError = false
	else
		active.message = ERROR_MESSAGES[result.error] or FALLBACK_ERROR
		active.isError = true
	end
	active.draft = active.confirmed
	-- Also correct when the session closed while waiting for the server.
	VehicleAppearance.preview(active.model, active.confirmed)
	if session == active then
		render(active)
	end
end

local function reset()
	local active = session
	if active then
		setDraft(active.confirmed)
	end
end

local function distanceTo(model: Model): number
	local character = Players.LocalPlayer.Character
	if not character then
		return 0
	end
	return (character:GetPivot().Position - model:GetPivot().Position).Magnitude
end

-- Whether the car was left somewhere the player is not, such as out on the test track. The lobby is
-- large, so a car in its bay never counts.
local function isFarAway(model: Model): boolean
	return model:GetAttribute(Constants.IN_BAY_ATTRIBUTE) ~= true
		and distanceTo(model) > DrivingConfig.returnDistance
end

-- The player's car, if it is the one they have picked.
local function getSelected(): Model?
	local model = VehicleController.getOwn()
	return if model and VehicleAppearance.getDefinition(model) == selected then model else nil
end

-- Brings the picked car out, or back to its bay if it is already out.
local function spawnSelected()
	if isSpawning then
		return
	end
	isSpawning = true
	hud.setMessage("Bringing your car out...")
	local result = VehicleController.requestSpawn(selected.id)
	isSpawning = false
	hud.setMessage(if result.ok then "" else ERROR_MESSAGES[result.error] or FALLBACK_ERROR)
end

local function onMainAction()
	local model = getSelected()
	if isBlocked or session then
		return
	end
	if ShopRun.active() then
		ShopRun.act(hud)
		return
	end
	local own = VehicleController.getOwn()
	if own and own:GetAttribute("LiftState") and own:GetAttribute("LiftState") ~= "Lowered" then
		hud.setMessage("Lower the car at the illuminated lift console first")
		return
	end
	if model and not isFarAway(model) then
		openSession(model)
	else
		spawnSelected()
	end
end

local function updateTablet()
	if tablet then
		tablet.update(available(), selected.displayName, ShopRun.status(), hud.getAction())
	end
end
local function refreshAction()
	if ShopRun.active() then
		marker.show(nil)
		ShopRun.refresh(hud)
		updateTablet()
		return
	end
	local own = VehicleController.getOwn()
	local model = getSelected()
	local name = selected.displayName
	if own and own:GetAttribute("LiftState") and own:GetAttribute("LiftState") ~= "Lowered" then
		hud.setAction("Lift  /  " .. tostring(own:GetAttribute("LiftState")))
	elseif not model then
		hud.setAction(`Bring out {name}`)
	elseif isFarAway(model) then
		hud.setAction(`Return {name}`)
	else
		hud.setAction("Customize")
	end
	hud.setCar(
		if not Players.LocalPlayer:GetAttribute("MatchId") and #choices > 1 then name else nil
	)

	updateTablet()
	local needsMarker = own and not session and not isBlocked and distanceTo(own) > MARKER_DISTANCE
	marker.show(if needsMarker then own else nil)
end

-- Picks the next car. Nothing changes in the garage until the player brings it out.
local function nextCar()
	if
		Players.LocalPlayer:GetAttribute("MatchId")
		or session
		or isBlocked
		or isSpawning
		or ShopRun.active()
	then
		return
	end
	local index = table.find(choices, selected) or 0
	selected = choices[index % #choices + 1]
	hud.setMessage("")
	refreshAction()
end

local function onGarageAction(action: unknown)
	if type(action) ~= "string" or session or isBlocked then
		return
	end
	if ShopRun.active() then
		return
	end
	if action == CUSTOMIZE_PROMPT then
		onMainAction()
		return
	end
	local notice = `{action}: not open yet`
	hud.setMessage(notice)
	task.delay(NOTICE_SECONDS, function()
		hud.clearMessage(notice)
	end)
end

local function listenToGarage()
	local remote = ReplicatedStorage:WaitForChild(GARAGE_REMOTE, GARAGE_REMOTE_TIMEOUT)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(onGarageAction)
	end
end

local function bindInput()
	-- C and Y open the session, and close it again. B closes it.
	ContextActionService:BindAction("CustomizeToggle", function(_, state)
		if state == Enum.UserInputState.Begin then
			if session then
				closeSession()
			else
				-- Spawning waits for the server, so it must not block the input handler.
				task.spawn(onMainAction)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.C, Enum.KeyCode.ButtonY)

	ContextActionService:BindAction("NextCar", function(_, state)
		-- In the panel and while driving, these keys belong to something else.
		if session or isBlocked then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			nextCar()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.G, Enum.KeyCode.DPadRight)

	ContextActionService:BindAction("CustomizeClose", function(_, state)
		if not session then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			closeSession()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB)
end

-- Closes the session and hides its button, until called again with false for the same reason.
-- Several things can block it at once, such as driving and standing in the showroom.
function CustomizationController.setBlocked(blocked: boolean, reason: string?)
	local key = reason or "Driving"
	if blocked then
		blockReasons[key] = true
	else
		blockReasons[key] = nil
	end
	isBlocked = next(blockReasons) ~= nil
	if isBlocked then
		if ShopRun.active() then
			ShopRun.cancel()
			hud.setMessage("")
		end
		closeSession()
	end
	hud.setVisible(not isBlocked)
	refreshAction()
end

function CustomizationController.openRound(id: string): boolean
	local model = VehicleController.getOwn()
	if isBlocked or not model or model:GetAttribute("VehicleId") ~= id then
		return false
	end
	if not session then
		openSession(model)
	end
	return session ~= nil
end

function CustomizationController.commitRound(): boolean
	if isConfirming then
		return false
	end
	confirm()
	return not session or not session.isError
end

function CustomizationController.start()
	local player = Players.LocalPlayer

	local screen = Elements.create("ScreenGui", {
		Name = "Customization",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	hud = Hud.new(screen, onMainAction, nextCar)
	tablet = Tablet.new(screen, onMainAction, available)
	player:GetAttributeChangedSignal("MatchId"):Connect(function()
		if player:GetAttribute("MatchId") then
			ShopRun.cancel()
		end
		updateTablet()
	end)
	marker = CarMarker.new(player:WaitForChild("PlayerGui"))
	panel = CustomizationPanel.new(screen, {
		onColor = function(colorHex)
			editDraft(function(build)
				build.paint.colorHex = colorHex
			end)
		end,
		onFinish = function(finish)
			editDraft(function(build)
				build.paint.finish = finish
			end)
		end,
		onPart = function(slot, partId)
			editDraft(function(build)
				build.parts[slot] = partId
			end)
		end,
		onSuspension = function(preset)
			editDraft(function(build)
				build.suspension = preset
			end)
		end,
		onTab = function(name)
			CameraController.lookFrom(TAB_VIEWS[name] or DEFAULT_VIEW)
		end,
		onReset = reset,
		onConfirm = confirm,
		onShopRun = function()
			local active = session
			if
				not active
				or active.isPending
				or player:GetAttribute("MatchId")
				or BuildRules.same(active.draft, active.confirmed)
			then
				return
			end
			closeSession()
			marker.show(nil)
			ShopRun.start(screen, active.model, active.confirmed, active.draft, hud)
			updateTablet()
		end,
		onClose = closeSession,
		onLayout = CameraController.setCoveredArea,
	})

	VehicleController.observeOwn(function(model)
		if ShopRun.active() then
			ShopRun.cancel()
			hud.setMessage("")
		end
		local active = session
		if active and active.model ~= model then
			closeSession()
		end
		selected = (model and VehicleAppearance.getDefinition(model)) or selected
		refreshAction()
	end)
	task.spawn(function()
		while task.wait(ACTION_REFRESH_SECONDS) do
			refreshAction()
		end
	end)
	player.CharacterRemoving:Connect(function()
		ShopRun.cancel()
		hud.setMessage("")
		closeSession()
	end)
	bindInput()
	task.spawn(listenToGarage)
	hud.setVisible(not isBlocked)
end

return CustomizationController
