--[[
	The bug reporter every playtester can open with F6, the Report Bug button or the gamepad. The
	device's readings are taken when it opens, so the last ten seconds show the problem and not the
	typing. The player is told what is sent before they send it.
]]

local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local DevToolsConfig = require(Shared.Config.DevToolsConfig)
local PlaceRules = require(Shared.DevTools.PlaceRules)
local ReportRules = require(Shared.DevTools.ReportRules)
local ClientLog = require("./ClientLog")
local Elements = require("../UI/Elements")
local FlightRecorder = require("./FlightRecorder")
local RemoteClient = require("../Network/RemoteClient")
local Screenshot = require("./Screenshot")
local Telemetry = require("./Telemetry")
local ToolkitUi = require("./ToolkitUi")

export type FeedbackForm = { toggle: () -> (), setOpen: (isOpen: boolean) -> () }

local ERRORS: { [string]: string } = {
	InvalidCategory = "Choose what it is about.",
	InvalidSeverity = "Choose how bad it is.",
	DescriptionTooShort = "Describe what happened in a few words.",
	RateLimited = "You just sent some reports. Wait about 20 seconds and press Send again.",
	Disabled = "Reports are switched off in this game right now.",
}
local SCREENSHOT_RESULTS: { [string]: string } = {
	Saved = "Saved to your Roblox captures. Games cannot attach pictures to a report, so share it"
		.. " with the team yourself if it helps.",
	NotSaved = "The screenshot was not saved.",
	Unsupported = "The game cannot take a screenshot here. Use your device's own screenshot button.",
}

local FeedbackForm = {}

local function capture(): ReportRules.ClientDiagnostics
	local car = Telemetry.car()
	local simulator = car and car.simulator
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.zero
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local numbers: { [string]: number } = {
		fps = Telemetry.fps(),
		frameMs = Telemetry.frameMs(),
		pingMs = Telemetry.pingMs(),
		memoryMb = Telemetry.memoryMb(),
		receiveKbps = Stats.DataReceiveKbps + Stats.PhysicsReceiveKbps,
		screenWidth = view.X,
		screenHeight = view.Y,
		cameraX = eye.X,
		cameraY = eye.Y,
		cameraZ = eye.Z,
		uptime = Workspace.DistributedGameTime,
	}
	if simulator then
		numbers.groundedWheels = simulator.groundedWheels
		numbers.gear = simulator.gear
	end
	return {
		numbers = numbers,
		words = {
			device = Telemetry.device(),
			input = Telemetry.input(),
			activity = Telemetry.activity(),
			quality = Telemetry.quality(),
			locale = LocalizationService.RobloxLocaleId,
		},
		logs = ClientLog.list(),
		samples = FlightRecorder.snapshot(),
	}
end

function FeedbackForm.new(parent: ScreenGui, build: string): FeedbackForm
	local diagnostics: ReportRules.ClientDiagnostics = capture()
	local position = Vector3.zero
	local isSending = false
	local showForm: () -> ()

	local function begin()
		diagnostics = capture()
		position = Telemetry.frame().Position
		showForm()
	end
	local window = ToolkitUi.window(
		"ReportBug",
		"Report a problem",
		parent,
		Vector2.new(640, 680),
		function(isOpen)
			if isOpen then
				begin()
			end
		end
	)
	local page = ToolkitUi.page("Form", window.body)

	local function showDone(id: string, isSaved: boolean)
		ToolkitUi.clear(page)
		page.CanvasPosition = Vector2.zero
		ToolkitUi.heading(page, "Thank you, it was sent")
		ToolkitUi.text(
			page,
			if isSaved
				then "The report is saved. Its number:"
				else "The game received it but could not store it yet. It keeps trying while this"
					.. " server runs. The number:",
			Elements.Colors.text
		)
		ToolkitUi.copyable(page, id)
		ToolkitUi.text(page, "Where you were:")
		ToolkitUi.copyable(page, PlaceRules.toCommand(position.X, position.Y, position.Z))
		ToolkitUi.text(
			page,
			"Press a line to select it, then copy it with Ctrl+C, or Copy on a phone."
		)
		local row = ToolkitUi.flow(page)
		ToolkitUi.action(row, "Report another", begin)
		ToolkitUi.action(row, "Close", function()
			window.setOpen(false)
		end)
	end

	function showForm()
		ToolkitUi.clear(page)
		page.CanvasPosition = Vector2.zero
		ToolkitUi.heading(page, "What is it about?")
		local category = ToolkitUi.choices(page, ReportRules.CATEGORIES, nil)
		ToolkitUi.heading(page, "How bad is it?")
		local severity = ToolkitUi.choices(page, ReportRules.SEVERITIES, nil)
		ToolkitUi.heading(page, "What happened?")
		local description = ToolkitUi.input(page, "Describe it in a sentence or two", 96)
		local details = ToolkitUi.input(page, "Optional: what were you doing? Does it repeat?", 72)

		local note = ToolkitUi.text(
			page,
			"Sent with it: your username, where you are, your car and the last"
				.. ` {DevToolsConfig.recorder.seconds} seconds of driving, your device type, its speed`
				.. " and connection, and recent game errors. No chat, sound or pictures."
				.. ` Build {build}.`
		)
		note.TextSize = 14
		local status = ToolkitUi.text(page, "", Elements.Colors.danger)
		local function say(text: string, isProblem: boolean)
			status.Text = text
			status.TextColor3 = if isProblem
				then Elements.Colors.danger
				else Elements.Colors.mutedText
		end

		local row = ToolkitUi.flow(page)
		local sendButton: TextButton
		sendButton = ToolkitUi.action(row, "Send report", function()
			if isSending then
				return
			end
			local submission: ReportRules.Submission = {
				category = category.get() or "",
				severity = severity.get() or "",
				description = description.Text,
				details = details.Text,
				client = diagnostics,
			}
			-- The same check the server makes, so mistakes show at once.
			local checked = ReportRules.parse(submission)
			if not checked.ok then
				say(ERRORS[checked.error] or "Something is missing.", true)
				return
			end
			isSending = true
			sendButton.Text = "Sending..."
			say("", false)
			local result = RemoteClient.invoke("SubmitReport", submission)
			isSending = false
			if not status.Parent then
				return
			end
			sendButton.Text = "Send report"
			if result.ok then
				showDone(result.value.id, result.value.isSaved)
			else
				-- What they typed stays, so they can try again.
				say(ERRORS[result.error] or "It could not be sent. Please try again.", true)
			end
		end)
		sendButton.BackgroundColor3 = Elements.Colors.accent
		sendButton.TextColor3 = Elements.Colors.onAccent

		ToolkitUi.action(row, "Snap Screenshot to Device", function()
			say("", false)
			local outcome = Screenshot.take(function()
				window.frame.Visible = false
			end, function()
				window.frame.Visible = window.isOpen()
			end)
			diagnostics.words.screenshot = outcome
			if status.Parent then
				say(SCREENSHOT_RESULTS[outcome], false)
			end
		end)
		ToolkitUi.action(row, "Cancel", function()
			window.setOpen(false)
		end)
	end

	return {
		toggle = function()
			window.setOpen(not window.isOpen())
		end,
		setOpen = window.setOpen,
	}
end

return FeedbackForm
