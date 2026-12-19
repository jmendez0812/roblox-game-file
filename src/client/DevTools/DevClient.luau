--[[
	Sends developer commands and turns refusals into words. The server decides whether to obey.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local RemoteClient = require("../Network/RemoteClient")

local MESSAGES: { [string]: string } = {
	NotAllowed = "The server does not count you as a developer.",
	Disabled = "That tool is switched off in DevToolsConfig.",
	NoVehicle = "You have no car out. Spawn one first.",
	NoRoom = "There is no free space there.",
	NoResetSpace = "There is no free space there.",
	NotForCars = "Cars cannot go there.",
	NoFreeBay = "Every bay is taken.",
	NoCharacter = "Your character is not ready.",
	VehicleInUse = "The car is busy. Try again in a moment.",
	DoorIsMoving = "That door is still moving.",
	TestIsRunning = "Another test is running.",
	InvalidPlace = "That is not a place. Use three numbers: x y z.",
	RateLimited = "Too many commands at once. Wait a moment.",
	ReportNotFound = "That report is not here any more.",
	InvalidMinimum = "Choose from 1 player to a full match.",
}

local DevClient = {}

function DevClient.call(name: string, argument: { [string]: any }?): Types.RemoteResult<any>
	return RemoteClient.invoke("DevCommand", name, argument)
end

function DevClient.explain(code: string): string
	return MESSAGES[code] or `The server answered "{code}".`
end

return DevClient
