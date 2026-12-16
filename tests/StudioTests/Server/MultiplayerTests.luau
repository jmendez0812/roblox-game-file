--[[
	Two players at once: whose car is whose, what each sees of the other, and what a player without
	permission can do.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Harness = require("./Harness")
local Server = ServerScriptService.Server
local DevPermissions = require(Server.DevTools.DevPermissions)
local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local DrivingService = require(Server.Services.DrivingService)
local ReportRules = require(ReplicatedStorage.Shared.DevTools.ReportRules)
local TeleportTools = require(Server.DevTools.TeleportTools)
local VehicleService = require(Server.Services.VehicleService)

local function add(id: string, name: string, run: (player: Player, test: Harness.Context) -> ())
	Harness.add("Multiplayer", `multi.{id}`, name, run, { mode = "multi" })
end

local function otherThan(player: Player, test: Harness.Context): Player
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			return other
		end
	end
	test.need(false, "a second player is here")
	error("unreachable")
end

local function carOf(player: Player): VehicleService.ActiveVehicle
	return VehicleService.get(player) :: VehicleService.ActiveVehicle
end

local function startLine(): CFrame
	return (TeleportTools.find("track.StartFinish") :: any).frame
end

-- Holds a character still at `frame` while `run` happens.
local function blockWith(player: Player, frame: CFrame, run: () -> ())
	local character = player.Character :: Model
	local root = character.PrimaryPart :: BasePart
	local before = character:GetPivot()
	root.Anchored = true
	character:PivotTo(frame)
	task.wait(0.5)
	local succeeded, problem = pcall(run)
	character:PivotTo(before)
	root.Anchored = false
	-- Anchoring took the character from its player, who could not walk or use prompts without it.
	root:SetNetworkOwner(player)
	if not succeeded then
		error(problem, 0)
	end
end

return function()
	add("cars", "Two players have separate cars", function(player, test)
		local other = otherThan(player, test)
		local id = Harness.vehicles()[1]
		Harness.bringOut(player, test, id, true)
		Harness.bringOut(other, test, id, true)
		local first, second = carOf(player).bay, carOf(other).bay
		test.check(first ~= second, `they use {first.Name} and {second.Name}`)
		for _, owner in { player, other } do
			local model = carOf(owner).model
			local root = model.PrimaryPart :: BasePart
			test.check(root:GetNetworkOwner() == owner, `{owner.Name} controls their own car`)
			test.check(model:GetAttribute("DriverUserId") == owner.UserId, `{owner.Name} drives it`)
		end
	end)

	add("seats", "Nobody can take another player's car", function(player, test)
		local other = otherThan(player, test)
		Harness.bringOut(player, test, Harness.vehicles()[1], false)
		local model = carOf(player).model
		local seat = model:FindFirstChild("DriverSeat") :: Seat
		local humanoid = (other.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
		seat:Sit(humanoid)
		task.wait(1)
		test.check(seat.Occupant ~= humanoid, "they are put out of the seat")
		test.check(model:GetAttribute("DriverUserId") == nil, "the car has no driver")
		local reset = Harness.call(other, 10, "invoke", "ResetVehicle")
		test.check(reset.error == "NotDriving", `they cannot reset it: {reset.error}`)
		test.check(Harness.call(player, 15, "enter") == true, "its owner can still get in")
		-- They once could not drive at all after this.
		Harness.bringOut(other, test, Harness.vehicles()[1], true)
	end)

	add("replication", "Each player sees the other drive", function(player, test)
		local other = otherThan(player, test)
		Harness.bringOut(player, test, Harness.vehicles()[2], true)
		test.need(TeleportTools.moveCar(player, startLine(), false).ok, "the car is on the track")
		TeleportTools.moveCharacter(other, startLine() * CFrame.new(16, 0, 10))
		task.wait(1)
		-- The other screen runs about a second behind when three Studio windows share one PC.
		task.spawn(function()
			Harness.client(player, test, 10, "garage.drive", { seconds = 4 })
		end)
		Harness.client(other, test, 20, "garage.seesMoving", {
			carName = carOf(player).model.Name,
			seconds = 4,
		})
		task.wait(1)
	end)

	add("exit_blocked", "Getting out avoids the other player", function(player, test)
		local other = otherThan(player, test)
		Harness.bringOut(player, test, Harness.vehicles()[1], true)
		TeleportTools.moveCar(player, startLine(), false)
		task.wait(1)
		local root = carOf(player).model.PrimaryPart :: BasePart
		local side = root.Size.X / 2 + DrivingConfig.exitGap
		local spot = root.CFrame * Vector3.new(-side, 0, 0)
		local stand = Vector3.new(spot.X, DrivingConfig.standHeight, spot.Z)
		blockWith(other, CFrame.new(stand), function()
			local left = Harness.call(player, 15, "leave")
			test.need(left.ok, `the driver gets out: {if left.ok then "yes" else left.error}`)
			local at = Vector3.new(left.value.x, left.value.y, left.value.z)
			local away = (at - stand).Magnitude
			test.check(away > DrivingConfig.standWidth, string.format("%.1f studs apart", away))
		end)
	end)

	add("reset_blocked", "A reset avoids the other player", function(player, test)
		local other = otherThan(player, test)
		Harness.bringOut(player, test, Harness.vehicles()[1], true)
		local point = Workspace.TestTrack.ResetPoints:GetChildren()[1] :: BasePart
		blockWith(other, point.CFrame * CFrame.new(0, 3.2, 0), function()
			local result = DrivingService.reset(player, true)
			test.need(result.ok, `it resets: {if result.ok then "yes" else result.error}`)
			local away = (carOf(player).model:GetPivot().Position - point.Position).Magnitude
			test.check(away > 3, string.format("%.1f studs from the blocked point", away))
		end)
	end)

	add("permission", "A normal player cannot use the toolkit", function(player, test)
		local other = otherThan(player, test)
		DevPermissions.setRevoked(other.UserId, true)
		local succeeded, problem = pcall(function()
			local gravity = Workspace.Gravity
			local tries: { { any } } = {
				{ "spawnCar", { vehicle = Harness.vehicles()[1] } },
				{ "teleport", { x = 400, y = 3, z = 0 } },
				{ "tune", { key = "gravity", value = 0.5 } },
				{ "setDoor", { door = "all", state = "closed" } },
				{ "reports", {} },
				{ "runTest", { test = "project.config" } },
			}
			for _, try in tries do
				local result = Harness.call(other, 10, "invoke", "DevCommand", try[1], try[2])
				local isRefused = not result.ok and result.error == "NotAllowed"
				test.check(isRefused, `{try[1]}: {if result.ok then "allowed" else result.error}`)
			end
			test.check(VehicleService.get(other) == nil, "they got no car from it")
			test.check(Workspace.Gravity == gravity, "gravity did not change")

			local words = `Second player {math.random(100000, 999999)}`
			local sent = Harness.call(other, 20, "invoke", "SubmitReport", {
				category = ReportRules.CATEGORIES[1].id,
				severity = ReportRules.SEVERITIES[1].id,
				description = words,
				details = "",
				client = {},
			})
			test.check(
				sent.ok,
				`they can report a problem: {if sent.ok then "yes" else sent.error}`
			)
			local answer =
				Harness.call(player, 10, "invoke", "DevCommand", "reports", { search = words })
			local report = answer.ok and answer.value.reports[1]
			test.need(report ~= nil and report ~= false, "the developer sees that report")
			test.check(report.userId == other.UserId, "it carries the sender's real id")
		end)
		DevPermissions.setRevoked(other.UserId, false)
		if not succeeded then
			error(problem, 0)
		end
	end)

	-- Last, because the second player is gone after it.
	add("leaving", "A player who leaves takes their car along", function(player, test)
		local other = otherThan(player, test)
		Harness.bringOut(other, test, Harness.vehicles()[1], true)
		local model, bay = carOf(other).model, carOf(other).bay
		other:Kick("The multiplayer test is over")
		local deadline = os.clock() + 10
		while other.Parent and os.clock() < deadline do
			task.wait()
		end
		task.wait(0.5)
		test.check(model.Parent == nil, "their car is gone")
		Harness.bringOut(player, test, Harness.vehicles()[1], false)
		test.check(carOf(player).bay == bay, `their bay is free again: {carOf(player).bay.Name}`)
	end)
end
