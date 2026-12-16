--[[
	The game with the developer toolkit switched off ("disabled"), and with a mistake in its
	configuration ("broken"). `scripts/studio-test` changes DevToolsConfig in a copy of the place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Harness = require("./Harness")
local ReportRules = require(ReplicatedStorage.Shared.DevTools.ReportRules)

local COMMANDS = { "spawnCar", "teleport", "tune", "setDoor", "reports", "runTest", "places" }

local function refusesAll(player: Player, test: Harness.Context, code: string)
	for _, name in COMMANDS do
		local result = Harness.call(player, 10, "invoke", "DevCommand", name, {})
		local isRefused = not result.ok and result.error == code
		test.check(isRefused, `{name}: {if result.ok then "allowed" else result.error}`)
	end
end

local function sendReport(player: Player): any
	return Harness.call(player, 20, "invoke", "SubmitReport", {
		category = ReportRules.CATEGORIES[1].id,
		severity = ReportRules.SEVERITIES[1].id,
		description = "Sent by the switch tests",
		details = "",
		client = {},
	})
end

local function drives(player: Player, test: Harness.Context)
	Harness.bringOut(player, test, Harness.vehicles()[1], true)
	Harness.client(player, test, 20, "drive.settling")
end

local function add(
	mode: string,
	id: string,
	name: string,
	run: (player: Player, test: Harness.Context) -> ()
)
	Harness.add("Switches", `{mode}.{id}`, name, run, { mode = mode })
end

return function()
	add("disabled", "commands", "Switched off: every command is refused", function(player, test)
		local info = Harness.call(player, 10, "invoke", "GetToolkitInfo")
		test.check(info.ok and info.value.isDeveloper == false, "nobody is a developer")
		refusesAll(player, test, "NotAllowed")
	end)
	add("disabled", "buttons", "Switched off: only Report Bug is shown", function(player, test)
		Harness.client(player, test, 20, "toolkit.buttons", { dev = false, feedback = true })
	end)
	add("disabled", "report", "Switched off: reports still work", function(player, test)
		local sent = sendReport(player)
		test.check(sent.ok, `the report is taken: {if sent.ok then sent.value.id else sent.error}`)
	end)
	add("disabled", "driving", "Switched off: the game still works", drives)

	add("broken", "commands", "Broken settings: every command is refused", function(player, test)
		refusesAll(player, test, "Disabled")
		local sent = sendReport(player)
		test.check(sent.error == "Disabled", `a report is refused honestly: {sent.error}`)
	end)
	add("broken", "buttons", "Broken settings: no button is shown", function(player, test)
		Harness.client(player, test, 20, "toolkit.buttons", { dev = false, feedback = false })
	end)
	add("broken", "driving", "Broken settings: the game still works", drives)
end
