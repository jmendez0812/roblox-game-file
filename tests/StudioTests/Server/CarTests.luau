--[[
	What every car must do: stand in every bay, be entered and left, be swapped, use the lifts, the
	dyno, the rack and the doors, reach the track, and drive it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Harness = require("./Harness")
local Server = ServerScriptService.Server
local DrivingService = require(Server.Services.DrivingService)
local EnvironmentTools = require(Server.DevTools.EnvironmentTools)
local GarageLayout = (require)(ReplicatedStorage.Garage.GarageLayout) :: any
local GarageVehicles = (require)(ReplicatedStorage.Garage.GarageVehicles) :: any
local TeleportTools = require(Server.DevTools.TeleportTools)
local VehicleService = require(Server.Services.VehicleService)
local VehicleTools = require(Server.DevTools.VehicleTools)

-- From a ramp's end to the middle of a car that has not reached it yet.
local APPROACH = 14
local DECKS: { [string]: number } = { ScissorLift = 1.31, DynoBay = 1.03, AlignmentRack = 2.61 }
-- How a car drives the track, from tests/StudioTests/Agent/DriveTests.luau, and how long each may take.
local DRIVES: { { id: string, name: string, seconds: number } } = {
	{ id = "settling", name = "stands still on its suspension", seconds = 20 },
	{ id = "acceleration", name = "accelerates in a straight line", seconds = 40 },
	{ id = "braking", name = "brakes and reverses", seconds = 40 },
	{ id = "steering", name = "steers at any speed", seconds = 40 },
	{ id = "handbrake", name = "slides and stops on the handbrake", seconds = 30 },
	{ id = "terrain", name = "stays level over hills, bumps and the ramp", seconds = 110 },
	{ id = "collisions", name = "survives walls and cones", seconds = 40 },
	{ id = "wheels", name = "has wheels that roll with the road", seconds = 20 },
	{ id = "camera", name = "is followed smoothly by the camera", seconds = 30 },
	{ id = "suspension", name = "lands from a drop", seconds = 20 },
	{ id = "top_speed", name = "is stable at top speed", seconds = 40 },
	{ id = "full_lap", name = "drives a full lap", seconds = 110 },
	{ id = "tight_turns", name = "gets round the tight turns", seconds = 70 },
	{ id = "reset", name = "resets wherever it is", seconds = 110 },
	{ id = "leaving", name = "can be left and entered again", seconds = 110 },
	{ id = "tight_exits", name = "can be left in tight spots", seconds = 60 },
}

local function toWorld(position: { number }): Vector3
	return (Workspace.Garage :: Model):GetPivot() * Vector3.new(table.unpack(position))
end

local function toDirection(direction: { number }): Vector3
	return (Workspace.Garage :: Model)
		:GetPivot()
		:VectorToWorldSpace(Vector3.new(table.unpack(direction)))
end

-- Every way onto each prop of one kind: from both ends, forwards and backwards.
local function climbs(kind: string): { { [string]: any } }
	local list = {}
	for _, prop in GarageLayout.props do
		if prop.prop ~= kind then
			continue
		end
		local size, center = prop.size, prop.center
		local isWide = size[1] > size[3]
		local reach = (if isWide then size[1] else size[3]) / 2 + APPROACH
		for _, side in { 1, -1 } do
			local offset = if isWide then { side * reach, 0, 0 } else { 0, 0, side * reach }
			-- The pivot is the middle of the deck. The box also holds consoles, and a ramp that some
			-- have on one side only.
			local middle = { prop.pivot[1], 0, prop.pivot[3] }
			local from = if isWide
				then { center[1] + offset[1], 0, middle[3] }
				else { middle[1], 0, center[3] + offset[3] }
			for _, isReverse in { false, true } do
				table.insert(list, {
					label = `{prop.name} from {if side == 1 then "its high" else "its low"} side`
						.. (if isReverse then " in reverse" else ""),
					from = toWorld(from),
					center = toWorld(middle),
					deck = DECKS[kind],
					isReverse = isReverse,
				})
			end
		end
	end
	return list
end

-- Drives every way onto the props of one kind, without the show cars standing on them. A way is left
-- out only where no car fits, and a prop that no way reaches fails.
local function climbAll(player: Player, test: Harness.Context, kind: string)
	GarageVehicles.setAllHeroCars(Workspace.Garage, false)
	EnvironmentTools.setDoor("all", "open")
	task.wait(1.2)
	local succeeded, problem = pcall(function()
		local used: { [string]: number } = {}
		for _, way in climbs(kind) do
			local name = string.match(way.label, "^%S+") :: string
			used[name] = used[name] or 0
			local heading = (way.center - way.from).Unit * (if way.isReverse then -1 else 1)
			local frame = CFrame.lookAlong(way.from + Vector3.yAxis, heading)
			local moved = DrivingService.moveTo(player, frame, { { right = 0, forward = 0 } })
			if moved.ok then
				used[name] += 1
				Harness.client(player, test, 60, "garage.climb", way)
			else
				test.note(`no room: {way.label}`)
			end
		end
		for name, count in used do
			test.check(count > 0, `{name} can be reached from {count} ways`)
		end
	end)
	GarageVehicles.setAllHeroCars(Workspace.Garage, true)
	EnvironmentTools.setDoor("all", "rest")
	if not succeeded then
		error(problem, 0)
	end
end

-- From the aisle through a track door to the gate and onto the start straight.
local function exitPoints(opening: any): { Vector3 }
	local x, z = opening.position[1], opening.position[3]
	local points: { { number } }
	if math.abs(x) < 1 then
		points = { { x, 0, z + 40 }, { x, 0, z - 10 } }
	else
		-- A lift stands in front of each outer door, so cars turn in from the aisle.
		local side = math.sign(x)
		points = {
			{ x - side * 27, 0, z + 24 },
			{ x - side * 10, 0, z + 7 },
			{ x + side * 2, 0, z - 5 },
			{ x + side * 2, 0, z - 14 },
		}
	end
	local gate = GarageLayout.anchors.TrackLink.position
	table.insert(points, { x * 0.5, 0, (z + gate[3]) / 2 - 8 })
	table.insert(points, { 0, 0, gate[3] - 4 })
	table.insert(points, { 0, 0, gate[3] - 30 })
	local world: { Vector3 } = {}
	for _, point in points do
		table.insert(world, toWorld(point))
	end
	return world
end

return function()
	for _, id in Harness.vehicles() do
		local function add(
			name: string,
			title: string,
			run: (player: Player, test: Harness.Context) -> ()
		)
			Harness.add("Garage", `car.{id}.{name}`, title, run, { vehicle = id })
		end

		add("bays", `{id} stands in and leaves every bay`, function(player, test)
			Harness.bringOut(player, test, id, true)
			for _, bay in Workspace.Garage.Bays:GetChildren() do
				local pivot = bay.CFrame * CFrame.new(0, bay.Size.Y / 2, 0)
				local moved = DrivingService.moveTo(player, pivot, { { right = 0, forward = 0 } })
				if not test.check(moved.ok, `{bay.Name} has room`) then
					continue
				end
				local model = (VehicleService.get(player) :: any).model
				task.wait(0.6)
				local away = (model:GetPivot().Position - pivot.Position).Magnitude
				test.check(away < 0.5, string.format("%s: %.2f studs off its mark", bay.Name, away))
				Harness.client(player, test, 20, "garage.leaveBay", {
					label = `out of {bay.Name}`,
					distance = 12,
				})
			end
		end)

		add("ownership", `{id} belongs to its driver`, function(player, test)
			Harness.bringOut(player, test, id, true)
			local model = (VehicleService.get(player) :: any).model
			local root = model.PrimaryPart
			test.check(root:GetNetworkOwner() == player, "the driver controls its physics")
			test.check(model:GetAttribute("DriverUserId") == player.UserId, "it names its driver")
			local left = Harness.call(player, 15, "leave")
			test.check(left.ok, `the driver can get out: {if left.ok then "yes" else left.error}`)
			task.wait(2)
			test.check(root.Anchored, "the empty car is parked")
			test.check(model:GetAttribute("DriverUserId") == nil, "it names no driver")
		end)

		add("swap", `{id} swaps with the other cars`, function(player, test)
			for _, other in Harness.vehicles() do
				if other == id then
					continue
				end
				Harness.bringOut(player, test, id, true)
				local start = TeleportTools.find("track.StartFinish") :: any
				local moved = TeleportTools.moveCar(player, start.frame, false)
				test.need(moved.ok, "it can be taken to the start line")
				task.wait(0.5)
				local at = (VehicleService.get(player) :: any).model:GetPivot().Position
				local swapped = VehicleTools.swap(player, other)
				test.need(
					swapped.ok,
					`{id} becomes {other}: {if swapped.ok then "yes" else swapped.error}`
				)
				Harness.call(player, 10, "waitForCar", other)
				local fresh = (VehicleService.get(player) :: any).model
				local away = (fresh:GetPivot().Position - at).Magnitude
				test.check(away < 12, string.format("it stands %.1f studs from there", away))
				test.check(DrivingService.isDriven(player), "the player is still driving")
				local from = fresh:GetPivot().Position
				Harness.call(player, 5, "press", { Throttle = 1 })
				task.wait(1.5)
				Harness.call(player, 5, "press", {})
				local driven = (fresh:GetPivot().Position - from).Magnitude
				test.check(driven > 10, string.format("%s drives off: %.0f studs", other, driven))
			end
		end)

		add("lifts", `{id} drives onto every scissor lift`, function(player, test)
			Harness.bringOut(player, test, id, true)
			climbAll(player, test, "ScissorLift")
		end)
		add("dyno", `{id} drives onto the dyno`, function(player, test)
			Harness.bringOut(player, test, id, true)
			climbAll(player, test, "DynoBay")
		end)
		add("rack", `{id} drives onto the alignment rack`, function(player, test)
			Harness.bringOut(player, test, id, true)
			climbAll(player, test, "AlignmentRack")
		end)

		add("exits", `{id} reaches the track through every door`, function(player, test)
			Harness.bringOut(player, test, id, true)
			local count = 0
			for _, opening in GarageLayout.openings do
				if opening.kind == "track_exit" then
					count += 1
					Harness.client(player, test, 60, "garage.route", {
						label = opening.name,
						points = exitPoints(opening),
						speed = 20,
						seconds = 40,
					})
				end
			end
			test.check(count == 3, `{count} track doors were driven`)
		end)

		add("doorways", `{id} fits through the wing and bay doors`, function(player, test)
			Harness.bringOut(player, test, id, true)
			EnvironmentTools.setDoor("all", "open")
			task.wait(1.2)
			for _, opening in GarageLayout.openings do
				if opening.kind ~= "showroom" and opening.kind ~= "bay_door" then
					continue
				end
				local middle, along = toWorld(opening.position), toDirection(opening.forward)
				local isIn = math.abs(opening.position[1]) > 100
				-- The rack and the dyno start behind the bay doors.
				local reach = if isIn then 10 else 14
				for _, way in { 1, -1 } do
					local from = middle - along * reach * way
					local frame = CFrame.lookAlong(from + Vector3.yAxis, along * way)
					local moved =
						DrivingService.moveTo(player, frame, { { right = 0, forward = 0 } })
					if moved.ok then
						Harness.client(player, test, 30, "garage.route", {
							label = `{opening.name} {if way == 1 then "eastward" else "westward"}`,
							points = { from, middle + along * reach * way },
							speed = 12,
							seconds = 15,
						})
					else
						test.note(`no room before {opening.name} going {way}`)
					end
				end
			end
			EnvironmentTools.setDoor("all", "rest")
		end)

		add("recovery", `{id} recovers inside the garage`, function(player, test)
			Harness.bringOut(player, test, id, true)
			local east = toDirection({ 1, 0, 0 })
			-- A low car on its side soon falls back on its wheels, so those are held until the reset.
			for _, case in
				{
					{
						label = "on its roof in the aisle",
						at = { 0, 0, -50 },
						roll = 1,
					},
					{
						label = "on its roof on a lift",
						at = { -47, 1.31, 0 },
						roll = 1,
					},
					{
						label = "on its side on a lift",
						at = { -47, 1.31, 0 },
						roll = 0.5,
						isHeld = true,
					},
					{
						label = "on its side half off a lift",
						at = { -47, 1.31, 0 },
						shift = 2.5,
						roll = 0.5,
						isHeld = true,
					},
					{
						label = "on its side against a wall",
						at = { 60, 0, 86 },
						roll = 0.5,
						isHeld = true,
					},
				} :: { any }
			do
				Harness.client(player, test, 40, "garage.recover", {
					label = case.label,
					at = toWorld(case.at),
					heading = east,
					roll = case.roll,
					isHeld = case.isHeld == true,
					shift = case.shift or 0,
				})
				task.wait(1)
			end
		end)

		for _, drive in DRIVES do
			Harness.add(
				"Track",
				`track.{id}.{drive.id}`,
				`{id} {drive.name}`,
				function(player, test)
					Harness.bringOut(player, test, id, true)
					Harness.client(player, test, drive.seconds, `drive.{drive.id}`)
				end,
				{ vehicle = id }
			)
		end
	end
end
