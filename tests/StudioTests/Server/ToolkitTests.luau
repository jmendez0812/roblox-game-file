--[[
	The developer toolkit and the bug reporter with one player: what the panel does, that nothing a
	client sends can break a command, and that a player without permission gets nothing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Harness = require("./Harness")
local Server = ServerScriptService.Server
local DevCommands = require(Server.DevTools.DevCommands)
local DevPermissions = require(Server.DevTools.DevPermissions)
local DrivingService = require(Server.Services.DrivingService)
local FeedbackService = require(Server.DevTools.FeedbackService)
local TeleportTools = require(Server.DevTools.TeleportTools)
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)
local VehicleTools = require(Server.DevTools.VehicleTools)

-- Without runTest, which would start a test inside a test.
local COMMANDS = string.split(
	"places teleport spawnCar swapCar despawnCar repairCar unflipCar resetBuild readTuning tune "
		.. "resetTuning doors setDoor setTime setLighting resetEnvironment serverStats tests reports "
		.. "report setReportStatus",
	" "
)

local function add(id: string, name: string, run: (player: Player, test: Harness.Context) -> ())
	Harness.add("Toolkit", `toolkit.{id}`, name, run)
end

local function findReport(words: string): any
	local result = FeedbackService.list({ search = words }) :: any
	return result.value.reports[1]
end

local function toStart(player: Player)
	TeleportTools.moveCar(player, (TeleportTools.find("track.StartFinish") :: any).frame, false)
	task.wait(0.5)
end

return function()
	add("buttons", "A developer sees both buttons", function(player, test)
		Harness.client(player, test, 20, "toolkit.buttons", { dev = true, feedback = true })
	end)
	add("pages", "Every page of the panel opens", function(player, test)
		Harness.client(player, test, 60, "toolkit.pages")
	end)
	add("teleport", "Teleporting from the panel", function(player, test)
		Harness.client(player, test, 40, "toolkit.teleport")
	end)
	add("car", "Spawning, swapping and tuning from the panel", function(player, test)
		local ids = Harness.vehicles()
		Harness.client(player, test, 60, "toolkit.car", {
			first = { id = ids[1], name = VehicleConfig[ids[1]].displayName },
			second = { id = ids[2], name = VehicleConfig[ids[2]].displayName },
		})
	end)
	add("world", "Doors, time and lighting from the panel", function(player, test)
		Harness.client(player, test, 40, "toolkit.world")
	end)
	add("visuals", "Every visualizer draws and cleans up", function(player, test)
		Harness.bringOut(player, test, Harness.vehicles()[1], true)
		toStart(player)
		Harness.client(player, test, 60, "toolkit.visuals")
	end)
	add("overlay", "Every overlay reading has a value", function(player, test)
		Harness.bringOut(player, test, Harness.vehicles()[1], true)
		Harness.client(player, test, 30, "toolkit.overlay")
	end)

	add("car_tools", "Repair, unflip and the recovery area", function(player, test)
		local id = Harness.vehicles()[1]
		Harness.bringOut(player, test, id, true)
		toStart(player)
		test.check(VehicleTools.repair(player).ok, "a driven car is repaired")
		Harness.call(player, 10, "waitForCar", id)
		test.check(DrivingService.isDriven(player), "its driver stays in it")
		local moved = VehicleTools.unflip(player, true)
		test.check(
			moved.ok,
			`it goes to the recovery area: {if moved.ok then "yes" else moved.error}`
		)
		test.check(VehicleTools.resetBuild(player).ok, "its build can be reset")
	end)

	add("bad_input", "No argument can break a command", function(player, test)
		local bad: { any } = {
			0 / 0,
			math.huge,
			-1,
			"",
			"all",
			string.rep("x", 5000),
			true,
			{},
			{ 1, 2, 3 },
			{ x = 0 / 0, y = math.huge, z = "1" },
			{ x = 1e30, y = 0, z = 0, withCar = true },
			{ place = {}, vehicle = {}, door = {}, state = {}, time = {}, preset = {}, test = {} },
			{ vehicle = "no_such_car", place = "nowhere", key = "walkspeed", value = "fast" },
			{ key = "topSpeed", value = 0 / 0, id = "../x", status = "Deleted", category = 5 },
		}
		local answered = 0
		for _, name in COMMANDS do
			for index, argument in bad do
				local succeeded, result: any = pcall(DevCommands.run, player, name, argument)
				if succeeded and type(result) == "table" and type(result.ok) == "boolean" then
					answered += 1
				else
					test.check(false, `{name} answers argument {index}: {result}`)
				end
			end
		end
		test.check(answered == #COMMANDS * #bad, `{answered} calls got a proper answer`)
		for _, name in { "noSuchCommand", 5, {}, true } :: { any } do
			local result = DevCommands.run(player, name, nil)
			local isRefused = not result.ok and result.error == "UnknownCommand"
			test.check(isRefused, `"{tostring(name)}" is not a command`)
		end
		task.wait(1.2)
		DevCommands.run(player, "resetEnvironment", nil)
		task.wait(1.2)
	end)

	add("permission", "Without permission every command is refused", function(player, test)
		DevPermissions.setRevoked(player.UserId, true)
		local succeeded, problem = pcall(function()
			for _, name in { "runTest", table.unpack(COMMANDS) } do
				local result = Harness.call(player, 10, "invoke", "DevCommand", name, {
					vehicle = Harness.vehicles()[1],
					isDeveloper = true,
				})
				local isRefused = not result.ok and result.error == "NotAllowed"
				test.check(isRefused, `{name}: {if result.ok then "allowed" else result.error}`)
				-- Slower than the remote's own limit, which would answer instead.
				task.wait(0.15)
			end
			local info = Harness.call(player, 10, "invoke", "GetToolkitInfo")
			test.need(info.ok, "the client can ask who it is")
			local value = info.value
			test.check(value.isDeveloper == false, "it is told it is not a developer")
			test.check(not value.hasTests and not value.hasOverlay, "and is offered no tools")
		end)
		DevPermissions.setRevoked(player.UserId, false)
		if not succeeded then
			error(problem, 0)
		end
	end)

	add("report", "A report goes from the form to the panel", function(player, test)
		local id = Harness.vehicles()[1]
		Harness.bringOut(player, test, id, true)
		TeleportTools.moveCar(player, (TeleportTools.find("track.Bumps") :: any).frame, false)
		Harness.call(player, 5, "press", { Throttle = 1 })
		task.wait(1.5)
		Harness.call(player, 5, "press", { Brake = 0.5 })
		task.wait(1)
		Harness.call(player, 5, "press", {})
		local words = `Studio test report {math.random(100000, 999999)}`
		Harness.client(player, test, 40, "toolkit.report", { words = words })

		local summary = findReport(words)
		test.need(summary ~= nil, "the server has it")
		local found = (FeedbackService.get(summary.id) :: any).value
		local server, client = found.report.server, found.report.client
		test.check(summary.userId == player.UserId, "it names the player")
		test.check(server.vehicle ~= nil and server.vehicle.id == id, "it names the car")
		local at = (player.Character :: Model):GetPivot().Position
		test.check(
			math.abs(server.x - at.X) < 60 and math.abs(server.z - at.Z) < 60,
			`it has the server's position: {server.x}, {server.y}, {server.z}`
		)
		test.check(server.place ~= "", `it names the place: {server.place}`)
		test.check(#client.samples > 20, `the recorder has {#client.samples} moments`)
		local fastest = 0
		for _, sample in client.samples do
			fastest = math.max(fastest, sample[5])
		end
		test.check(fastest > 5, string.format("they show the drive: up to %.0f studs/s", fastest))
		test.check(client.numbers.fps > 1, `the client measured {client.numbers.fps} fps`)
		test.check(found.webhook == "Off", `it says no webhook was used: {found.webhook}`)
		test.note(`saved to the DataStore: {found.isSaved}`)

		Harness.client(player, test, 40, "toolkit.review", { words = words })
		local status = (FeedbackService.get(summary.id) :: any).value.report.summary.status
		test.check(status == "Fixed", `its status is {status}`)
	end)

	add("report_limits", "Reports are limited and checked", function(player, test)
		local function send(report: any): any
			return Harness.call(player, 10, "invoke", "SubmitReport", report)
		end
		-- Long enough for two more calls, whatever was sent before.
		task.wait(41)
		local refused = send({ category = "Nonsense", severity = 5, description = {} })
		test.check(refused.error == "InvalidCategory", `a broken report: {refused.error}`)
		local answers = {}
		for _ = 1, 3 do
			table.insert(answers, send("spam").error)
		end
		test.check(
			table.find(answers, "RateLimited") ~= nil,
			`too many are refused: {table.concat(answers, ", ")}`
		)
	end)
end
