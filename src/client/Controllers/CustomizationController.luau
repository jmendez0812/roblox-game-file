--[[
	Runs the customization session: getting a car, previewing paint on this screen, and
	asking the server to make it real.

	`draft` is what the player sees. `confirmed` is what the server has accepted. Anything
	not confirmed is undone when the session ends or the server refuses it.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Types = require(ReplicatedStorage.Shared.Types)
local VehicleAppearance = require(ReplicatedStorage.Shared.Vehicles.VehicleAppearance)
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)
local CameraController = require("./CameraController")
local Elements = require("../UI/Elements")
local Hud = require("../UI/Hud")
local PaintPanel = require("../UI/PaintPanel")
local RemoteClient = require("../Network/RemoteClient")
local VehicleController = require("./VehicleController")

local STARTER_VEHICLE_ID = "tuner_coupe_01"

local ERROR_MESSAGES: { [string]: string } = {
	RateLimited = "Too many changes at once. Try again in a moment.",
	NoFreeBay = "Every garage bay is taken right now.",
	NoVehicle = "Your car is no longer in the garage.",
	NetworkError = "Connection problem. Please try again.",
	RemoteUnavailable = "Connection problem. Please try again.",
}
local FALLBACK_ERROR = "Something went wrong. Please try again."

type Session = {
	model: Model,
	title: string,
	confirmed: Types.Paint,
	draft: Types.Paint,
	isPending: boolean,
	message: string,
	isError: boolean,
	diedConnection: RBXScriptConnection?,
}

local session: Session? = nil
local isSpawning = false
local controls: any = nil
local hud: Hud.Hud
local panel: PaintPanel.PaintPanel

local CustomizationController = {}

local function samePaint(a: Types.Paint, b: Types.Paint): boolean
	return a.colorHex == b.colorHex and a.finish == b.finish
end

local function render(active: Session)
	local isChanged = not samePaint(active.draft, active.confirmed)
	panel.render({
		title = active.title,
		paint = active.draft,
		isChanged = isChanged,
		isPending = active.isPending,
		message = if active.message == "" and isChanged
			then "Preview only until you confirm"
			else active.message,
		isError = active.isError,
	})
end

local function setDraft(colorHex: string?, finish: Types.PaintFinish?)
	local active = session
	if not active or active.isPending then
		return
	end
	active.draft = {
		colorHex = colorHex or active.draft.colorHex,
		finish = finish or active.draft.finish,
	}
	active.message = ""
	active.isError = false
	VehicleAppearance.applyPaint(active.model, active.draft)
	render(active)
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
	VehicleAppearance.applyPaint(active.model, active.confirmed)
	VehicleController.setOthersHidden(false)
	panel.close()
	CameraController.release()
	controls:Enable()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	hud.setVisible(true)
end

local function openSession(model: Model)
	local paint = VehicleAppearance.readPaint(model)
	if session or not paint then
		return
	end

	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local definition = VehicleConfig[model:GetAttribute("VehicleId") :: string]
	local active: Session = {
		model = model,
		title = if definition then definition.displayName else "Your car",
		confirmed = paint,
		draft = paint,
		isPending = false,
		message = "",
		isError = false,
		diedConnection = humanoid.Died:Connect(closeSession),
	}
	session = active

	hud.setMessage("")
	hud.setVisible(false)
	controls:Disable()
	-- The player list would cover the panel and its close button.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	VehicleController.setOthersHidden(true)
	CameraController.focus(model)
	render(active)
	panel.open()
end

local function confirm()
	local active = session
	if not active or active.isPending or samePaint(active.draft, active.confirmed) then
		return
	end

	active.isPending = true
	active.message = ""
	render(active)

	local result = RemoteClient.invoke("SetPaint", active.draft)

	active.isPending = false
	if result.ok then
		active.confirmed = result.value
		active.message = "Paint applied"
		active.isError = false
	else
		active.message = ERROR_MESSAGES[result.error] or FALLBACK_ERROR
		active.isError = true
	end
	active.draft = active.confirmed
	-- Also correct when the session closed while waiting for the server.
	VehicleAppearance.applyPaint(active.model, active.confirmed)
	if session == active then
		render(active)
	end
end

local function reset()
	local active = session
	if active then
		setDraft(active.confirmed.colorHex, active.confirmed.finish)
	end
end

local function spawnStarter()
	if isSpawning then
		return
	end
	isSpawning = true
	hud.setMessage("Bringing your car out...")
	local result = VehicleController.requestSpawn(STARTER_VEHICLE_ID)
	isSpawning = false
	hud.setMessage(if result.ok then "" else ERROR_MESSAGES[result.error] or FALLBACK_ERROR)
end

local function onMainAction()
	local model = VehicleController.getOwn()
	if model then
		openSession(model)
	else
		spawnStarter()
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

function CustomizationController.start()
	local player = Players.LocalPlayer
	local playerModule = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
	controls = (require)(playerModule :: any):GetControls()

	local screen = Elements.create("ScreenGui", {
		Name = "Customization",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	hud = Hud.new(screen, onMainAction)
	panel = PaintPanel.new(screen, {
		onColor = function(colorHex)
			setDraft(colorHex, nil)
		end,
		onFinish = function(finish)
			setDraft(nil, finish)
		end,
		onReset = reset,
		onConfirm = confirm,
		onClose = closeSession,
		onLayout = CameraController.setCoveredArea,
	})

	VehicleController.observeOwn(function(model)
		local active = session
		if active and active.model ~= model then
			closeSession()
		end
		local starterName = VehicleConfig[STARTER_VEHICLE_ID].displayName
		hud.setAction(if model then "Customize" else `Bring out {starterName}`)
	end)
	player.CharacterRemoving:Connect(closeSession)
	bindInput()
	hud.setVisible(true)
end

return CustomizationController
