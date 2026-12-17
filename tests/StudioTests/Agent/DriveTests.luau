--[[
	How a car drives on the test track: settling, speed, steering, terrain, collisions, resets and
	getting out. Every function is one test, run by the agent while the player sits in their car.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Car = require("./Car")
local Powertrain = require(ReplicatedStorage.Shared.Driving.Powertrain) :: any
local Constants = require(ReplicatedStorage.Shared.Constants) :: any
local HandlingConfig = require(ReplicatedStorage.Shared.Config.HandlingConfig) :: any
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig) :: any

local player = Players.LocalPlayer
local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client") :: any
local CharacterControls = (require)(client.Controllers.CharacterControls) :: any

local EAST = Vector3.xAxis
local WEST = -Vector3.xAxis

local f, press, speed, tilt, place = Car.format, Car.press, Car.speed, Car.tilt, Car.place
local watch, flip, touching, isDriving = Car.watch, Car.flip, Car.touching, Car.isDriving
local enter, reset, line, arc = Car.enter, Car.reset, Car.line, Car.arc

local DriveTests = {}

-- From the middle of the first straight to the inner face of the wall beside it.
local WALL = 26

local function reporter(test: any): (boolean, string, string) -> ()
	return function(isOk, name, detail)
		test.check(isOk, `{name}: {detail}`)
	end
end

local function follow(path: { Car.Point }, seconds: number)
	local seen = Car.follow(path, seconds)
	press({ Brake = 1 })
	watch(3, function()
		return speed() < 1
	end)
	press({})
	return seen
end

local function screen(): any
	return (player:WaitForChild("PlayerGui") :: any).Driving
end

local function dial(name: string): string
	return screen().Dial[name].Text
end

-- Seconds from standing to 60 mph on a flat road, from the car's settings alone.
local function expectedSixty(): number
	local engine = HandlingConfig[Car.model:GetAttribute("VehicleId")].engine
	local powertrain = Powertrain.new(engine)
	local now, seconds, throttle = 0, 0, 0
	local step = 1 / 60
	while now < 96 and seconds < 20 do
		throttle = math.min(throttle + engine.throttleResponse * step, 1)
		local input = { direction = 1, throttle = throttle, brake = 0 }
		local drive = Powertrain.step(engine, powertrain, input, now, step)
		now += (drive - Powertrain.resistance(engine, now)) * step
		seconds += step
	end
	return seconds
end

function DriveTests.settling(test: any)
	local report = reporter(test)
	place(130, 0, EAST, 0)
	watch(2)
	local height = Car.restingHeight(1)
	local pivot = Car.model:GetPivot().Position
	report(
		math.abs(height) < 0.1 and math.abs(pivot.X - 130) < 0.3,
		"stands still at its modelled height",
		`height {f(height)}, rolled {f(pivot.X - 130)}, {dial("Gear")}`
	)
	-- A spring that is too strong for the frame rate throws the car from side to side for ever.
	local rest = watch(2)
	report(rest.tilt < 0.5, "does not tremble", `tilts up to {f(rest.tilt)} degrees`)
end

function DriveTests.acceleration(test: any)
	local report = reporter(test)
	place(106, 0, EAST, 0)
	watch(1)
	press({ Throttle = 1 })
	local sixty = watch(12, function()
		return speed() >= 96
	end)
	local x = Car.root.Position.X
	local expected = expectedSixty()
	report(
		math.abs(sixty.time / expected - 1) < 0.15,
		"0 to 60 mph",
		`{f(sixty.time)} s of the {f(expected)} its settings give, over {f(x - 106)} studs, tilt {f(
			sixty.tilt
		)}`
	)
	local run = watch(3)
	report(
		math.abs(Car.root.Position.Z) < 2 and run.tilt < 6,
		"tracks straight",
		`drift {f(Car.root.Position.Z)}, tilt {f(run.tilt)}`
	)
	RunService.PreRender:Wait()
	local mph = Car.root.AssemblyLinearVelocity.Magnitude / 1.5966
	report(
		math.abs((tonumber(dial("Speed")) or 0) - mph) <= 2,
		"speedometer",
		`shows {dial("Speed")} at {f(mph)} mph, {dial("Gear")}, {dial("Rpm")}`
	)
end

function DriveTests.braking(test: any)
	local report = reporter(test)
	place(300, 0, EAST, 96)
	watch(0.3)
	local from = Car.root.Position.X
	press({ Brake = 1 })
	local stop = watch(5, function()
		return speed() < 1
	end)
	local distance = Car.root.Position.X - from
	report(
		distance > 50 and distance < 120 and math.abs(Car.root.Position.Z) < 2,
		"60 to 0 mph",
		`{f(stop.time)} s, {f(distance)} studs, tilt {f(stop.tilt)}`
	)
	watch(2.5)
	report(
		speed() < -10 and speed() > -45 and dial("Gear") == "R",
		"holding S then reverses",
		`{f(speed())} studs/s, gear {dial("Gear")}`
	)
	press({ Throttle = 1 })
	watch(2.5)
	report(speed() > 5, "W drives forward again", `{f(speed())} studs/s`)
end

function DriveTests.steering(test: any)
	local report = reporter(test)
	for _, start in { 30, 60, 96 } do
		for _, side in { "Left", "Right" } do
			place(600, 110, EAST, start)
			watch(0.2)
			press({ Throttle = 0.5, [side] = 1 })
			watch(0.6)
			local before = Car.root.CFrame.LookVector
			local turn = watch(0.5)
			local yaw = before:Cross(Car.root.CFrame.LookVector).Y
			local isRight = if side == "Left" then yaw > 0.05 else yaw < -0.05
			local rate = math.asin(math.clamp(math.abs(yaw), 0, 1)) / turn.time
			report(
				isRight and turn.slip < 20 and turn.tilt < 12,
				`turns {string.lower(side)} at {start}`,
				`radius {f(speed() / rate)}, slip {f(turn.slip)}, roll {f(turn.tilt)}`
			)
		end
	end
end

function DriveTests.handbrake(test: any)
	local report = reporter(test)
	place(600, 110, EAST, 60)
	watch(0.2)
	press({ Left = 1 })
	watch(0.3)
	press({ Left = 1, Handbrake = 1 })
	local slide = watch(1)
	local isLit = screen().Dial.Handbrake.Visible
	report(
		slide.slip > 10 and slide.tilt < 15 and isLit,
		"swings the tail out",
		`slip {f(slide.slip)}, roll {f(slide.tilt)}, light {isLit}`
	)
	press({ Handbrake = 1 })
	watch(4)
	report(math.abs(speed()) < 1, "stops the car", `{f(speed())} studs/s, {dial("Gear")}`)
end

function DriveTests.terrain(test: any)
	local report = reporter(test)
	local cases = {
		{
			name = "hills at 50 mph",
			x = 930,
			z = 220,
			heading = WEST,
			speed = 80,
			to = 600,
		},
		{
			name = "hills at 100 mph",
			x = 990,
			z = 220,
			heading = WEST,
			speed = 160,
			to = 590,
		},
		{
			name = "bumps at 30 mph",
			x = 530,
			z = 220,
			heading = WEST,
			speed = 48,
			to = 350,
		},
		{
			name = "bumps at 70 mph",
			x = 560,
			z = 220,
			heading = WEST,
			speed = 112,
			to = 350,
		},
		{ name = "ramp at 30 mph", x = 550, z = 145, heading = EAST, speed = 48, to = 760 },
		{ name = "ramp at 60 mph", x = 540, z = 145, heading = EAST, speed = 96, to = 850 },
	}
	for _, case in cases do
		place(case.x, case.z, case.heading, case.speed)
		press({ Throttle = 0.35 })
		local run = watch(9, function()
			return (Car.root.Position.X - case.to) * case.heading.X > 0
		end)
		local drift = Car.root.Position.Z - case.z
		press({ Brake = 0.5 })
		-- The next bumps start right after the hills, so it may take a moment to be level.
		local landing = watch(3, function()
			return tilt() < 4
		end)
		report(
			run.tilt < 25 and tilt() < 4 and math.abs(drift) < 8,
			case.name,
			`tilt {f(run.tilt)}, then {f(tilt())} after {f(landing.time)} s, height {f(run.height)}, `
				.. `spin {f(run.spin)}, drift {f(drift)}`
		)
	end
end

function DriveTests.collisions(test: any)
	local report = reporter(test)
	place(400, 0, (EAST - Vector3.zAxis * 0.35).Unit, 110)
	press({ Throttle = 1 })
	local scrape = watch(2)
	report(
		scrape.tilt < 25 and scrape.height < 2,
		"glancing a wall at 70 mph",
		`tilt {f(scrape.tilt)}, height {f(scrape.height)}, kept {f(speed())} studs/s`
	)
	place(500, 20, -Vector3.zAxis, 96)
	local crash = watch(2)
	report(
		crash.tilt < 45 and crash.height < 4 and tilt() < 5,
		"hitting a wall head-on at 60 mph",
		`tilt {f(crash.tilt)}, height {f(crash.height)}, spin {f(crash.spin)}`
	)
	place(310, 75, EAST, 60)
	press({ Throttle = 0.5 })
	local cones = watch(2.5)
	report(
		cones.tilt < 8 and speed() > 40,
		"driving through cones",
		`tilt {f(cones.tilt)}, kept {f(speed())} studs/s`
	)
end

function DriveTests.wheels(test: any)
	local report = reporter(test)
	local id = Car.model:GetAttribute("VehicleId")
	local radius = VehicleConfig[id].dimensions.wheelDiameter / 2
	place(300, 0, EAST, 40)
	press({ Throttle = 0.3 })
	watch(0.5)
	local weld: any = nil
	for _, item in Car.model:GetDescendants() do
		local isWheel = item:IsA("Weld") and item.Name == "FrontRightWheel"
		if isWheel and item.Part1.Name ~= "Brake" then
			weld = item
			break
		end
	end
	local travelled, turned, gap = 0, 0, 0
	local lastPosition, lastUp: any = Car.root.Position, nil
	for _ = 1, 90 do
		RunService.PreRender:Wait()
		local up = (weld.C0 * weld.C1:Inverse() * weld.C0:Inverse()).UpVector
		if lastUp then
			turned += math.acos(math.clamp(up:Dot(lastUp), -1, 1))
			travelled += (Car.root.Position - lastPosition).Magnitude
		end
		lastUp, lastPosition = up, Car.root.Position
		gap = math.max(gap, math.abs(weld.Part1.Position.Y - radius))
	end
	report(
		math.abs(turned * radius / travelled - 1) < 0.1 and gap < 0.3,
		"roll with the road",
		`turned for {f(turned * radius)} of {f(travelled)} studs, height off by {f(gap)}`
	)
end

function DriveTests.camera(test: any)
	local report = reporter(test)
	local camera = Workspace.CurrentCamera :: Camera
	place(250, 0, EAST, 0)
	watch(1.5)
	press({ Throttle = 1 })
	local low, high, worst, jolt = math.huge, 0, 0, 0
	local lastOffset, lastMove: any = nil, nil
	local time = 0
	while time < 5 do
		time += RunService.PreSimulation:Wait()
		local offset = Car.root.CFrame:PointToObjectSpace(camera.CFrame.Position)
		low, high = math.min(low, offset.Magnitude), math.max(high, offset.Magnitude)
		worst = math.max(worst, math.abs(math.deg(math.atan2(offset.X, offset.Z))))
		local move = lastOffset and offset - lastOffset
		if move and lastMove then
			jolt = math.max(jolt, (move - lastMove).Magnitude)
		end
		lastOffset, lastMove = offset, move
	end
	report(
		low > 10 and high < 30 and worst < 12 and jolt < 1,
		"follows smoothly from behind",
		`distance {f(low)} to {f(high)}, off center {f(worst)} degrees, jolt {f(jolt)}`
	)
end

function DriveTests.suspension(test: any)
	local report = reporter(test)
	place(250, 0, EAST, 0)
	watch(1)
	Car.model:PivotTo(CFrame.lookAlong(Vector3.new(250, 2.5, 0), EAST))
	local drop = watch(2)
	local lowest = math.huge
	for _ = 1, 60 do
		RunService.PostSimulation:Wait()
		lowest = math.min(lowest, Car.model:GetPivot().Position.Y)
	end
	local height = Car.model:GetPivot().Position.Y
	report(
		math.abs(height) < 0.1 and drop.tilt < 3 and lowest > -0.6,
		"lands from a drop and settles",
		`height {f(height)}, lowest {f(lowest)}, tilt {f(drop.tilt)}`
	)
end

function DriveTests.top_speed(test: any)
	local report = reporter(test)
	local handling = HandlingConfig[Car.model:GetAttribute("VehicleId")]
	local limit = handling.engine.maxSpeed
	-- The straight ends at x 1000, so a faster car has to brake sooner.
	local brakeAt = 1000 - limit ^ 2 / (2 * handling.brakes.force)
	place(205, 0, EAST, limit - 3)
	press({ Throttle = 1 })
	local run = watch(4, function()
		return Car.root.Position.X > brakeAt
	end)
	local drift = Car.root.Position.Z
	report(
		run.speed > limit * 0.9 and run.tilt < 4 and math.abs(drift) < 3 and run.spin < 0.3,
		"stays straight and level near top speed",
		`{f(run.speed)} studs/s ({f(run.speed / 1.5966)} mph), drift {f(drift)}, `
			.. `tilt {f(run.tilt)}, spin {f(run.spin)}`
	)
	press({ Brake = 1 })
	local stop = watch(6, function()
		return speed() < 1
	end)
	report(
		stop.slip < 6 and math.abs(Car.root.Position.Z) < 4 and Car.root.Position.X < 1030,
		"brakes in a straight line from top speed",
		`stopped at x {f(Car.root.Position.X)}, slip {f(stop.slip)} at {stop.slipAt}, `
			.. `drift {f(Car.root.Position.Z)}`
	)
end

function DriveTests.full_lap(test: any)
	local report = reporter(test)
	local path = {}
	line(path, Vector3.new(110, 0, 0), Vector3.new(840, 0, 0), 130)
	line(path, Vector3.new(840, 0, 0), Vector3.new(1000, 0, 0), 70)
	arc(path, 1000, 110, 1, 110, 70)
	line(path, Vector3.new(1000, 0, 220), Vector3.new(200, 0, 220), 70)
	for step = 0, 54 do
		local angle = math.pi * step / 55
		local at = Vector3.new(200 - math.sin(angle) * 110, 0, 110 + math.cos(angle) * 110)
		table.insert(path, { at = at, speed = 70 })
	end
	line(path, Vector3.new(200, 0, 0), Vector3.new(320, 0, 0), 70)
	place(110, 0, EAST, 0)
	watch(0.5)
	local lap = follow(path, 75)
	report(
		lap.finished and #lap.hits == 0 and lap.worst < 14 and lap.drops == 0,
		"drives a whole lap without hitting anything",
		`{f(lap.time)} s, off the line by up to {f(lap.worst)}, sudden slowdowns {lap.drops}, `
			.. `hit {if #lap.hits > 0 then table.concat(lap.hits, "; ") else "nothing"}`
	)
end

function DriveTests.tight_turns(test: any)
	local report = reporter(test)
	local path = {}
	line(path, Vector3.new(292, 0, 102), Vector3.new(470, 0, 102), 32)
	arc(path, 470, 116, 1, 14, 22)
	line(path, Vector3.new(470, 0, 130), Vector3.new(330, 0, 130), 32)
	arc(path, 330, 144, -1, 14, 22)
	line(path, Vector3.new(330, 0, 158), Vector3.new(498, 0, 158), 32)
	place(292, 102, EAST, 0)
	watch(0.5)
	local run = follow(path, 40)
	-- The hairpins have a radius of 14. A car that cannot turn that tightly comes out wider by twice
	-- the difference, however well it is driven.
	local id = Car.model:GetAttribute("VehicleId")
	local wheelbase = VehicleConfig[id].dimensions.wheelbase
	local radius = math.sqrt(
		(wheelbase / math.tan(math.rad(HandlingConfig[id].steering.maxAngle))) ^ 2
			+ (wheelbase / 2) ^ 2
	)
	local allowed = 6 + 2 * math.max(radius - 14, 0)
	report(
		run.finished and run.worst < allowed and #run.hits == 0,
		"takes both hairpins as tightly as its steering allows",
		`{f(run.time)} s, off the line by up to {f(run.worst)} of {f(allowed)}, `
			.. `hit {if #run.hits > 0 then table.concat(run.hits, "; ") else "nothing"}`
	)
end

function DriveTests.reset(test: any)
	local report = reporter(test)
	flip(400, 0, EAST)
	task.wait(1.5)
	local before = tilt()
	local result = reset()
	watch(1)
	report(
		result.ok
			and before > 90
			and tilt() < 2
			and math.abs(Car.root.Position.X - 400) < 10
			and Car.root.CFrame.LookVector.X > 0.95,
		"rights a car on its roof, facing the same way",
		`tilt {f(before)} to {f(tilt())}, at x {f(Car.root.Position.X)}, `
			.. `facing {f(Car.root.CFrame.LookVector.X)}`
	)
	press({ Throttle = 1 })
	watch(1.5)
	report(speed() > 15, "can drive after a reset", `{f(speed())} studs/s`)
	task.wait(2)

	local firstReset: any = nil
	task.spawn(function()
		firstReset = Car.invoke("ResetVehicle")
	end)
	task.wait()
	local secondReset = Car.invoke("ResetVehicle")
	while not firstReset do
		task.wait()
	end
	report(
		firstReset.ok and secondReset.error == "NotDriving",
		"concurrent reset requests are serialized",
		`first {tostring(firstReset.error or "ok")}, second {tostring(secondReset.error or "ok")}`
	)
	task.wait(1)

	-- On its side against the wall, so where it lay is no longer free.
	flip(500, -21, EAST, 0.5)
	task.wait(1.5)
	reset()
	watch(1)
	local against = touching()
	report(
		tilt() < 2 and #against == 0 and math.abs(Car.root.Position.Z) + Car.root.Size.X / 2 < WALL,
		"a car against a wall is put down clear of it",
		`z {f(Car.root.Position.Z)}, tilt {f(tilt())}, touching {table.concat(against, ", ")}`
	)
	task.wait(2)

	flip(812, 220, WEST)
	task.wait(1.5)
	reset()
	local hill = watch(1)
	press({ Throttle = 1 })
	watch(1.5)
	report(
		hill.tilt < 15 and speed() > 12 and #touching() == 0,
		"a car on a hill is put down along the slope",
		`tilt {f(hill.tilt)}, height {f(Car.model:GetPivot().Position.Y)}, then {f(speed())} studs/s`
	)
	task.wait(2)

	local times, worst = 0, math.huge
	for round = 1, 5 do
		local x = 250 + round * 90
		flip(x, if round % 2 == 0 then 8 else -8, EAST, round % 2 * 0.5 + 0.5)
		task.wait(1.2)
		local again = reset()
		watch(0.6)
		press({ Throttle = 1 })
		watch(1.2)
		local isGood = again.ok and tilt() < 3 and speed() > 12
		times += if isGood then 1 else 0
		worst = math.min(worst, speed())
		press({})
		task.wait(1.6)
	end
	report(times == 5, "five resets in a row", `{times} of 5 drove off, slowest {f(worst)}`)

	place(3000, 0, EAST, 0)
	local isBack = Car.waitUntil(4, function()
		return math.abs(Car.root.Position.X - 96) < 15 and math.abs(Car.root.Position.Z) < 35
	end)
	watch(0.5)
	report(
		isBack and #touching() == 0,
		"leaving the world returns to the recovery area",
		`at {f(Car.root.Position.X)}, {f(Car.root.Position.Z)}`
	)
	task.wait(1)
	local isUndone = false
	for step = 1, 14 do
		Car.model:PivotTo(CFrame.lookAlong(Vector3.new(300 + step % 2 * 500, 0, 0), EAST))
		isUndone = Car.waitUntil(0.5, function()
			return math.abs(Car.root.Position.X - 96) < 15
		end)
		if isUndone then
			break
		end
	end
	report(isUndone, "the server undoes repeated teleports", `x {f(Car.root.Position.X)}`)
	task.wait(1)
end

function DriveTests.leaving(test: any)
	local report = reporter(test)
	place(300, 0, EAST, 60)
	-- The server sees the car move a moment later than this client does.
	task.wait(0.6)
	local fast = Car.leave()
	report(fast.error == "TooFast", "refused at speed", tostring(fast.error))
	local build = Car.invoke("SetBuild", {})
	report(build.error == "VehicleInUse", "no customizing while driving", tostring(build.error))

	press({ Brake = 1 })
	watch(4, function()
		return speed() < 2
	end)
	press({})
	task.wait(0.3)
	local firstLeave: any = nil
	task.spawn(function()
		firstLeave = Car.leave()
	end)
	task.wait()
	local secondLeave = Car.invoke("LeaveVehicle")
	while not firstLeave do
		task.wait()
	end
	report(
		firstLeave.ok and secondLeave.error == "NotDriving",
		"concurrent exit requests are serialized",
		`first {tostring(firstLeave.error or "ok")}, second {tostring(secondLeave.error or "ok")}`
	)
	local left = firstLeave
	Car.waitUntil(2, function()
		return not isDriving()
	end)
	task.wait(1)
	local character = player.Character :: any
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local at = Car.root.CFrame:PointToObjectSpace(character:GetPivot().Position)
	local feet = character:GetPivot().Position.Y - humanoid.HipHeight - 1
	report(
		left.ok and not humanoid.Sit and at.X < -3 and at.X > -8 and math.abs(feet) < 0.5,
		"stands beside the driver's door",
		`at {f(at.X)} across, {f(at.Z)} along, feet {f(feet)} above the ground`
	)
	local start = character:GetPivot().Position
	-- The walking controls would overrule this with "no key pressed".
	CharacterControls.setEnabled(false)
	humanoid:Move(-Car.root.CFrame.RightVector)
	task.wait(1)
	humanoid:Move(Vector3.zero)
	CharacterControls.setEnabled(true)
	local walked = (character:GetPivot().Position - start).Magnitude
	report(walked > 5, "can walk away", `{f(walked)} studs in a second`)
	local cameraType = (Workspace.CurrentCamera :: Camera).CameraType
	report(
		character.Head.Transparency == 0
			and cameraType == Enum.CameraType.Custom
			and not screen().Enabled,
		"character, camera and screen are back to normal",
		`head {character.Head.Transparency}, camera {cameraType.Name}`
	)
	Car.waitUntil(4, function()
		return Car.root.Anchored
	end)
	report(Car.root.Anchored, "the empty car is parked", `anchored {Car.root.Anchored}`)
	local idle = Car.invoke("ResetVehicle")
	report(idle.error == "NotDriving", "no reset from outside", tostring(idle.error))

	report(enter(), "can get in again", `driver {Car.model:GetAttribute("DriverUserId")}`)
	press({ Throttle = 1 })
	watch(2)
	report(speed() > 25, "and drive again", `{f(speed())} studs/s`)

	-- Dying skips the normal way out.
	character = player.Character
	character:FindFirstChildOfClass("Humanoid").Health = 0
	local isFree = Car.waitUntil(3, function()
		return not isDriving()
	end)
	press({})
	Car.waitUntil(13, function()
		return Car.root.Anchored
	end)
	report(isFree and Car.root.Anchored, "dying frees and parks the car", `{Car.root.Anchored}`)
	Car.waitUntil(10, function()
		return player.Character ~= nil and player.Character ~= character
	end)
	task.wait(2)
	local back = Car.invoke("SpawnVehicle", Car.model:GetAttribute("VehicleId"))
	task.wait(0.5)
	report(
		back.ok and Car.model:GetAttribute(Constants.IN_BAY_ATTRIBUTE) == true,
		"the car can be returned to its bay",
		`x {f(Car.root.Position.X)}, same car {Car.model.Parent ~= nil}`
	)
	report(enter(), "and entered there", `x {f(Car.root.Position.X)}`)
end

function DriveTests.tight_exits(test: any)
	local report = reporter(test)
	if not isDriving() then
		enter()
	end
	local character = player.Character :: any
	local function leaveAt(frame: CFrame): (any, Vector3)
		press({})
		Car.model:PivotTo(frame)
		Car.root.AssemblyLinearVelocity = Vector3.zero
		Car.root.AssemblyAngularVelocity = Vector3.zero
		watch(1.5)
		local result = Car.leave()
		task.wait(1)
		return result, Car.root.CFrame:PointToObjectSpace(character:GetPivot().Position)
	end

	-- The driver's door is against the wall.
	local result, at = leaveAt(CFrame.lookAlong(Vector3.new(500, 0, -20.5), EAST))
	local wallZ = character:GetPivot().Position.Z
	report(
		result.ok and at.X > 3 and wallZ > -23,
		"by a wall, gets out on the other side",
		`at {f(at.X)} across, z {f(wallZ)}`
	)
	enter()

	local hit = Workspace:Raycast(Vector3.new(800, 20, 220), Vector3.new(0, -40, 0))
	local ground = if hit then hit.Position.Y else 0
	result, at = leaveAt(CFrame.lookAlong(Vector3.new(800, ground, 220), WEST))
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local feet = character:GetPivot().Position.Y - humanoid.HipHeight - 1
	local parameters = RaycastParams.new()
	parameters.FilterDescendantsInstances = { character }
	local below =
		Workspace:Raycast(character:GetPivot().Position, Vector3.new(0, -10, 0), parameters)
	local gap = if below then feet - below.Position.Y else 99
	report(
		result.ok and math.abs(gap) < 0.8 and math.abs(at.X) > 3,
		"on a hill, stands on the slope",
		`{f(gap)} above the ground, at {f(at.X)} across`
	)
	enter()

	local actions = game:GetService("ContextActionService")
	local count = 0
	for _ in actions:GetAllBoundActionInfo() do
		count += 1
	end
	result = Car.leave()
	task.wait(1)
	local leftOver = {}
	for name in actions:GetAllBoundActionInfo() do
		if string.find(name, "^Driving") then
			table.insert(leftOver, name)
		end
	end
	report(
		result.ok and #leftOver == 0 and not screen().Enabled,
		"leaves no driving controls behind",
		`{count} actions while driving, left over: {table.concat(leftOver, ", ")}`
	)
end

return DriveTests
