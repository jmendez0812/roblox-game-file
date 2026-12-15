--[[
	Turns keys and gamepad controls into driving input. Nothing else knows which device is used.

	To support another device, such as on-screen pedals, have it call `set` with a control's name
	and how far it is pressed. Each source is remembered separately and the strongest one counts.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local VehicleSimulator = require(ReplicatedStorage.Shared.Driving.VehicleSimulator)

export type Control = "Throttle" | "Brake" | "Left" | "Right" | "Handbrake"
export type Command = "Exit" | "Reset" | "CameraDistance" | "CameraCenter"

type Source = string

local HELD: { { control: Control, keys: { Enum.KeyCode } } } = {
	{ control = "Throttle", keys = { Enum.KeyCode.W, Enum.KeyCode.Up } },
	{ control = "Brake", keys = { Enum.KeyCode.S, Enum.KeyCode.Down } },
	{ control = "Left", keys = { Enum.KeyCode.A, Enum.KeyCode.Left } },
	{ control = "Right", keys = { Enum.KeyCode.D, Enum.KeyCode.Right } },
	{ control = "Handbrake", keys = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA } },
}
local PRESSED: { { command: Command, keys: { Enum.KeyCode } } } = {
	{ command = "Exit", keys = { Enum.KeyCode.E, Enum.KeyCode.ButtonX } },
	{ command = "Reset", keys = { Enum.KeyCode.R, Enum.KeyCode.DPadDown } },
	{ command = "CameraDistance", keys = { Enum.KeyCode.V, Enum.KeyCode.DPadUp } },
	{ command = "CameraCenter", keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonR3 } },
}
local TRIGGERS: { { control: Control, key: Enum.KeyCode } } = {
	{ control = "Throttle", key = Enum.KeyCode.ButtonR2 },
	{ control = "Brake", key = Enum.KeyCode.ButtonL2 },
}
local STICK_DEADZONE = 0.12
local ACTION_PREFIX = "Driving"
-- Above the default controls, so Space and A never reach the character.
local PRIORITY = Enum.ContextActionPriority.High.Value

local amounts: { [Control]: { [Source]: number } } = {}
local boundActions: { string } = {}
local focusConnection: RBXScriptConnection? = nil

local DrivingInput = {}

-- `amount` is how far the control is pressed, from 0 to 1.
function DrivingInput.set(control: Control, source: Source, amount: number)
	amounts[control] = amounts[control] or {}
	amounts[control][source] = amount
end

local function strongest(control: Control): number
	local most = 0
	local sources = amounts[control]
	if sources then
		for _, amount in sources do
			most = math.max(most, amount)
		end
	end
	return most
end

function DrivingInput.read(): VehicleSimulator.Input
	return {
		throttle = strongest("Throttle"),
		brake = strongest("Brake"),
		steer = strongest("Left") - strongest("Right"),
		handbrake = strongest("Handbrake") > 0.5,
	}
end

local function bind(
	name: string,
	keys: { Enum.KeyCode },
	handle: (state: Enum.UserInputState, input: InputObject) -> ()
)
	local action = ACTION_PREFIX .. name
	table.insert(boundActions, action)
	ContextActionService:BindActionAtPriority(action, function(_, state, input)
		handle(state, input)
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, table.unpack(keys))
end

function DrivingInput.start(onCommand: (Command) -> ())
	DrivingInput.stop()
	for _, item in HELD do
		bind(item.control, item.keys, function(state, input)
			local isDown = state == Enum.UserInputState.Begin
			DrivingInput.set(item.control, input.KeyCode.Name, if isDown then 1 else 0)
		end)
	end
	for _, item in PRESSED do
		bind(item.command, item.keys, function(state)
			if state == Enum.UserInputState.Begin then
				-- A command may wait for the server, so it must not block the input handler.
				task.spawn(onCommand, item.command)
			end
		end)
	end
	for _, item in TRIGGERS do
		bind(item.key.Name, { item.key }, function(_, input)
			DrivingInput.set(item.control, item.key.Name, input.Position.Z)
		end)
	end
	bind("Stick", { Enum.KeyCode.Thumbstick1 }, function(_, input)
		local x = input.Position.X
		local amount = math.clamp((math.abs(x) - STICK_DEADZONE) / (1 - STICK_DEADZONE), 0, 1)
		DrivingInput.set("Left", "Stick", if x < 0 then amount else 0)
		DrivingInput.set("Right", "Stick", if x > 0 then amount else 0)
	end)
	-- A key released in another window is never reported, and the car would keep going.
	focusConnection = UserInputService.WindowFocusReleased:Connect(function()
		table.clear(amounts)
	end)
end

function DrivingInput.stop()
	for _, action in boundActions do
		ContextActionService:UnbindAction(action)
	end
	table.clear(boundActions)
	if focusConnection then
		focusConnection:Disconnect()
		focusConnection = nil
	end
	table.clear(amounts)
end

return DrivingInput
