--[[
	Starts the bug reporter for players and the developer tools for developers, as the server allows.
	A player who is not a developer never gets the panel, and the server refuses their commands anyway.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientLog = require("./ClientLog")
local DevClient = require("./DevClient")
local Elements = require("../UI/Elements")
local FeedbackForm = require("./FeedbackForm")
local FlightRecorder = require("./FlightRecorder")
local RemoteClient = require("../Network/RemoteClient")
local Telemetry = require("./Telemetry")
local ToolkitUi = require("./ToolkitUi")

type Window = { toggle: () -> (), setOpen: (isOpen: boolean) -> () }

-- Above the game's other windows.
local WINDOW_ORDER = 60
local BUTTON_ORDER = 50

-- Only one is open at a time.
local windows: { Window } = {}

local ToolkitController = {}

local function offer(
	window: Window,
	name: string,
	parent: Instance,
	order: number,
	keys: { Enum.KeyCode }
)
	table.insert(windows, window)
	local function toggle()
		for _, other in windows do
			if other ~= window then
				other.setOpen(false)
			end
		end
		window.toggle()
	end

	local button = Elements.button({
		Name = name,
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Elements.Colors.surface,
		BackgroundTransparency = 0.15,
		LayoutOrder = order,
		Size = UDim2.fromScale(0, 1),
		Text = name,
		TextSize = 15,
		Parent = parent,
	}, toggle)
	Elements.create("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		Parent = button,
	})
	ContextActionService:BindAction(`Toggle{name}`, function(_, state)
		if state == Enum.UserInputState.Begin then
			task.spawn(toggle)
		end
		return Enum.ContextActionResult.Sink
	end, false, table.unpack(keys))
end

-- In the free part of Roblox's top bar, so it never covers the game's own buttons.
local function makeButtonRow(parent: Instance): Frame
	local screen = ToolkitUi.screen("ToolkitButtons", BUTTON_ORDER)
	screen.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	local row = Elements.create("Frame", {
		Name = "Row",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 7),
		Size = UDim2.new(1, -8, 1, -14),
		Parent = screen,
	}, {
		Elements.create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	screen.Parent = parent
	return row
end

-- Lets a developer paste the line from a report into the chat.
local function addTeleportCommand()
	local command = Instance.new("TextChatCommand")
	command.Name = "DevTeleport"
	command.PrimaryAlias = "/teleport"
	command.Triggered:Connect(function(_, text)
		local at = PlaceRules.parse(text)
		if not at then
			warn(`[DevTools] {DevClient.explain("InvalidPlace")}`)
			return
		end
		local result = DevClient.call("teleport", { x = at.x, y = at.y, z = at.z })
		if not result.ok then
			warn(`[DevTools] {DevClient.explain(result.error)}`)
		end
	end)
	command.Parent = TextChatService
end

function ToolkitController.start()
	local result = RemoteClient.invoke("GetToolkitInfo")
	if not result.ok then
		-- "Disabled" means the server could not start these tools, and has already said why.
		return
	end
	local info: Types.ToolkitInfo = result.value
	if not info.hasFeedback and not info.isDeveloper then
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	Telemetry.start()
	local buttons = makeButtonRow(playerGui)
	local screen = ToolkitUi.screen("Toolkit", WINDOW_ORDER)
	screen.Parent = playerGui

	if info.hasFeedback then
		ClientLog.start()
		FlightRecorder.start()
		local form = FeedbackForm.new(screen, info.build)
		offer(form, "Report Bug", buttons, 2, { Enum.KeyCode.F6, Enum.KeyCode.DPadLeft })
	end
	if info.isDeveloper then
		-- Loaded only now, so players never run it and a problem in it leaves the reporter working.
		local succeeded, problem = pcall(function()
			local panel = require("./DevPanel").new(screen, info)
			offer(panel, "Dev", buttons, 1, { Enum.KeyCode.F4, Enum.KeyCode.ButtonL3 })
			addTeleportCommand()
		end)
		if not succeeded then
			warn(`[DevTools] The developer panel is not available: {problem}`)
		end
	end
end

return ToolkitController
