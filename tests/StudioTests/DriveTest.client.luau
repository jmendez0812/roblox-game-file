--[[
	Drives the car around the test track inside Studio and prints what it measures. It presses the
	game's own controls and uses its prompt and remotes, so it tests the real systems together.

	Build it with: rojo build drive-test.project.json -o build/DriveTest.rbxl
	Then open that file in Studio and press Play. It is not part of the game's own project.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)
local DriveTestControl = ReplicatedStorage:WaitForChild("DriveTestControl") :: RemoteFunction
local player = Players.LocalPlayer
local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client") :: any
local CharacterControls = (require)(client.Controllers.CharacterControls) :: any
local DrivingController = (require)(client.Controllers.DrivingController) :: any
local DrivingInput = (require)(client.Controllers.DrivingInput) :: any
local RemoteClient = (require)(client.Network.RemoteClient) :: any

local VEHICLE_ID = "tuner_coupe_01"
local RADIUS = 1.1
local EAST = Vector3.xAxis
local WEST = -Vector3.xAxis

local passed, failed = 0, 0
local model: any, root: any

local function report(isOk: boolean, name: string, detail: string)
	if isOk then
		passed += 1
	else
		failed += 1
	end
	print(`[DriveTest] {if isOk then "ok  " else "FAIL"} {name}: {detail}`)
end

local function otherPlayer(): Player?
	for _, candidate in Players:GetPlayers() do
		if candidate ~= player and candidate.Character then
			return candidate
		end
	end
	return nil
end

local function placeOtherPlayer(target: Player, position: Vector3, facing: Vector3): boolean
	return DriveTestControl:InvokeServer(
		"PlaceOtherPlayer",
		target.UserId,
		position.X,
		position.Y,
		position.Z,
		facing.X,
		facing.Z
	) == true
end

local function restoreOtherPlayer(target: Player): boolean
	return DriveTestControl:InvokeServer("RestoreOtherPlayer", target.UserId) == true
end

local function f(value: number): string
	return string.format("%.2f", value)
end

local function press(controls: { [string]: number })
	for _, name in { "Throttle", "Brake", "Left", "Right", "Handbrake" } do
		DrivingInput.set(name, "Test", controls[name] or 0)
	end
end

local function speed(): number
	return root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
end

local function tilt(): number
	return math.deg(math.acos(math.clamp(root.CFrame.UpVector.Y, -1, 1)))
end

-- Degrees between where the car points and where it goes.
local function slip(): number
	local velocity = root.AssemblyLinearVelocity
	local side = velocity:Dot(root.CFrame.RightVector)
	return if velocity.Magnitude < 8
		then 0
		else math.deg(math.atan2(math.abs(side), math.abs(speed())))
end

-- Puts the car on the ground, already moving. The driver's client owns its physics.
local function place(x: number, z: number, heading: Vector3, startSpeed: number)
	press({})
	model:PivotTo(CFrame.lookAlong(Vector3.new(x, 0, z), heading))
	root.AssemblyAngularVelocity = Vector3.zero
	root.AssemblyLinearVelocity = heading * startSpeed
	RunService.PostSimulation:Wait()
end

-- Watches the car until `seconds` pass or `isDone` says so. Returns the extremes it saw.
local function watch(seconds: number, isDone: (() -> boolean)?)
	local seen = { time = 0, tilt = 0, height = 0, slip = 0, spin = 0, speed = 0, frames = 0 }
	while seen.time < seconds do
		seen.time += RunService.PostSimulation:Wait()
		seen.frames += 1
		seen.tilt = math.max(seen.tilt, tilt())
		seen.height = math.max(seen.height, model:GetPivot().Position.Y)
		seen.slip = math.max(seen.slip, slip())
		seen.spin = math.max(seen.spin, root.AssemblyAngularVelocity.Magnitude)
		seen.speed = math.max(seen.speed, math.abs(speed()))
		if isDone and isDone() then
			break
		end
	end
	return seen
end

-- Puts the car upside down, or on its side with `roll` of a half turn, still facing `heading`.
local function flip(x: number, z: number, heading: Vector3, roll: number?)
	press({})
	model:PivotTo(
		CFrame.lookAlong(Vector3.new(x, 4, z), heading) * CFrame.Angles(0, 0, math.pi * (roll or 1))
	)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

-- Solid things the car's body is inside or against, apart from the ground.
local function touching(): { string }
	local names = {}
	for _, part in Workspace:GetPartBoundsInBox(root.CFrame, root.Size + Vector3.one * 0.4) do
		local isOwn = part:IsDescendantOf(model) or part:IsDescendantOf(player.Character)
		if part.CanCollide and not isOwn and part.Name ~= "Ground" then
			table.insert(names, part.Name)
		end
	end
	return names
end

local function waitFor(seconds: number, check: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if check() then
			return true
		end
		task.wait()
	end
	return false
end

local function isDriving(): boolean
	return model:GetAttribute("DriverUserId") == player.UserId
end

local function enter(): boolean
	local character = player.Character :: any
	character:PivotTo(model:GetPivot() * CFrame.new(-5.5, 3, 0))
	task.wait(0.5)
	local prompt = root:WaitForChild("DrivePrompt", 5)
	prompt:InputHoldBegin()
	task.wait(0.1)
	prompt:InputHoldEnd()
	return waitFor(3, isDriving) and waitFor(2, function()
		return not root.Anchored
	end)
end

-- Resets the car and waits until the driver has it back.
local function reset(): any
	local result = RemoteClient.invoke("ResetVehicle")
	task.wait(0.1)
	waitFor(2, function()
		return not root.Anchored
	end)
	return result
end

-- Steers along `path`, a list of points with the speed wanted at each, and keeps count of
-- everything solid the body hits on the way. Stops at the end of the path or after `seconds`.
local function follow(path: { { at: Vector3, speed: number } }, seconds: number)
	local seen = { time = 0, worst = 0, hits = {} :: { string }, drops = 0, finished = false }
	local touch = root.Touched:Connect(function(part)
		local isOwn = part:IsDescendantOf(model) or part:IsDescendantOf(player.Character)
		if part.CanCollide and not isOwn and part.Name ~= "Ground" then
			table.insert(seen.hits, `{part.Name} at {f(root.Position.X)}, {f(root.Position.Z)}`)
		end
	end)
	local index, lastSpeed = 1, speed()
	while seen.time < seconds do
		seen.time += RunService.PostSimulation:Wait()
		local position = root.Position * Vector3.new(1, 0, 1)
		local nearest = math.huge
		for look = index, math.min(index + 40, #path) do
			local distance = (path[look].at - position).Magnitude
			if distance < nearest then
				nearest, index = distance, look
			end
		end
		seen.worst = math.max(seen.worst, nearest)
		if index >= #path then
			seen.finished = true
			break
		end
		local now = speed()
		if now < lastSpeed - 6 then
			seen.drops += 1
		end
		lastSpeed = now

		local ahead = 6 + math.abs(now) * 0.3
		local target = path[#path].at
		for look = index, #path do
			if (path[look].at - position).Magnitude > ahead then
				target = path[look].at
				break
			end
		end
		local toward = root.CFrame:PointToObjectSpace(target + Vector3.yAxis * root.Position.Y)
		local steer = math.clamp(math.atan2(-toward.X, -toward.Z) * 2.5, -1, 1)
		local wanted = path[index].speed
		press({
			Throttle = if now < wanted - 2 then 1 elseif now < wanted + 4 then 0.25 else 0,
			Brake = if now > wanted + 10 then 0.7 else 0,
			Left = math.max(steer, 0),
			Right = math.max(-steer, 0),
		})
	end
	touch:Disconnect()
	press({ Brake = 1 })
	watch(3, function()
		return speed() < 1
	end)
	press({})
	return seen
end

local function line(path: any, from: Vector3, to: Vector3, wanted: number)
	local steps = math.ceil((to - from).Magnitude / 2)
	for step = 0, steps - 1 do
		table.insert(path, { at = from:Lerp(to, step / steps), speed = wanted })
	end
end

-- A half circle around (x, z), from its low-Z end to its high-Z end. `side` is 1 to the east.
local function arc(path: any, x: number, z: number, side: number, radius: number, wanted: number)
	local steps = math.ceil(math.pi * radius / 2)
	for step = 0, steps - 1 do
		local angle = math.pi * step / steps
		local at = Vector3.new(x + side * math.sin(angle) * radius, 0, z - math.cos(angle) * radius)
		table.insert(path, { at = at, speed = wanted })
	end
end

local function screen(): any
	return (player:WaitForChild("PlayerGui") :: any).Driving
end

local function dial(name: string): string
	return screen().Dial[name].Text
end

local tests: { { name: string, run: () -> () } } = {
	{
		name = "settling",
		run = function()
			place(130, 0, EAST, 0)
			watch(2)
			local pivot = model:GetPivot().Position
			report(
				math.abs(pivot.Y) < 0.1 and tilt() < 1 and math.abs(pivot.X - 130) < 0.3,
				"stands still at its modelled height",
				`height {f(pivot.Y)}, tilt {f(tilt())}, rolled {f(pivot.X - 130)}, {dial("Gear")}`
			)
		end,
	},
	{
		name = "acceleration",
		run = function()
			place(106, 0, EAST, 0)
			watch(1)
			press({ Throttle = 1 })
			local sixty = watch(12, function()
				return speed() >= 96
			end)
			local x = root.Position.X
			report(
				sixty.time > 3.5 and sixty.time < 6.5,
				"0 to 60 mph",
				`{f(sixty.time)} s over {f(x - 106)} studs, tilt {f(sixty.tilt)}`
			)
			local run = watch(3)
			report(
				math.abs(root.Position.Z) < 2 and run.tilt < 6,
				"tracks straight",
				`drift {f(root.Position.Z)}, tilt {f(run.tilt)}`
			)
			RunService.PreRender:Wait()
			local mph = root.AssemblyLinearVelocity.Magnitude / 1.5966
			report(
				math.abs((tonumber(dial("Speed")) or 0) - mph) <= 2,
				"speedometer",
				`shows {dial("Speed")} at {f(mph)} mph, {dial("Gear")}, {dial("Rpm")}`
			)
		end,
	},
	{
		name = "braking",
		run = function()
			place(300, 0, EAST, 96)
			watch(0.3)
			local from = root.Position.X
			press({ Brake = 1 })
			local stop = watch(5, function()
				return speed() < 1
			end)
			local distance = root.Position.X - from
			report(
				distance > 50 and distance < 120 and math.abs(root.Position.Z) < 2,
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
		end,
	},
	{
		name = "steering",
		run = function()
			for _, start in { 30, 60, 96 } do
				for _, side in { "Left", "Right" } do
					place(600, 110, EAST, start)
					watch(0.2)
					press({ Throttle = 0.5, [side] = 1 })
					watch(0.6)
					local before = root.CFrame.LookVector
					local turn = watch(0.5)
					local yaw = before:Cross(root.CFrame.LookVector).Y
					local isRight = if side == "Left" then yaw > 0.05 else yaw < -0.05
					local rate = math.asin(math.clamp(math.abs(yaw), 0, 1)) / turn.time
					report(
						isRight and turn.slip < 20 and turn.tilt < 12,
						`turns {string.lower(side)} at {start}`,
						`radius {f(speed() / rate)}, slip {f(turn.slip)}, roll {f(turn.tilt)}`
					)
				end
			end
		end,
	},
	{
		name = "handbrake",
		run = function()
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
		end,
	},
	{
		name = "terrain",
		run = function()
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
					return (root.Position.X - case.to) * case.heading.X > 0
				end)
				local drift = root.Position.Z - case.z
				press({ Brake = 0.5 })
				watch(1)
				report(
					run.tilt < 25 and tilt() < 4 and math.abs(drift) < 8,
					case.name,
					`tilt {f(run.tilt)}, height {f(run.height)}, spin {f(run.spin)}, drift {f(drift)}`
				)
			end
		end,
	},
	{
		name = "collisions",
		run = function()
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
		end,
	},
	{
		name = "wheels",
		run = function()
			place(300, 0, EAST, 40)
			press({ Throttle = 0.3 })
			watch(0.5)
			local weld: any = nil
			for _, item in model:GetDescendants() do
				local isWheel = item:IsA("Weld") and item.Name == "FrontRightWheel"
				if isWheel and item.Part1.Name ~= "Brake" then
					weld = item
					break
				end
			end
			local travelled, turned, gap = 0, 0, 0
			local lastPosition, lastUp: any = root.Position, nil
			for _ = 1, 90 do
				RunService.PreRender:Wait()
				local up = (weld.C0 * weld.C1:Inverse() * weld.C0:Inverse()).UpVector
				if lastUp then
					turned += math.acos(math.clamp(up:Dot(lastUp), -1, 1))
					travelled += (root.Position - lastPosition).Magnitude
				end
				lastUp, lastPosition = up, root.Position
				gap = math.max(gap, math.abs(weld.Part1.Position.Y - RADIUS))
			end
			report(
				math.abs(turned * RADIUS / travelled - 1) < 0.1 and gap < 0.3,
				"roll with the road",
				`turned for {f(turned * RADIUS)} of {f(travelled)} studs, height off by {f(gap)}`
			)
		end,
	},
	{
		name = "camera",
		run = function()
			local camera = Workspace.CurrentCamera :: Camera
			place(250, 0, EAST, 0)
			watch(1.5)
			press({ Throttle = 1 })
			local low, high, worst, jolt = math.huge, 0, 0, 0
			local lastOffset, lastMove: any = nil, nil
			local time = 0
			while time < 5 do
				time += RunService.PreSimulation:Wait()
				local offset = root.CFrame:PointToObjectSpace(camera.CFrame.Position)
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
		end,
	},
	{
		name = "suspension",
		run = function()
			place(250, 0, EAST, 0)
			watch(1)
			model:PivotTo(CFrame.lookAlong(Vector3.new(250, 2.5, 0), EAST))
			local drop = watch(2)
			local lowest = math.huge
			for _ = 1, 60 do
				RunService.PostSimulation:Wait()
				lowest = math.min(lowest, model:GetPivot().Position.Y)
			end
			local height = model:GetPivot().Position.Y
			report(
				math.abs(height) < 0.1 and drop.tilt < 3 and lowest > -0.6,
				"lands from a drop and settles",
				`height {f(height)}, lowest {f(lowest)}, tilt {f(drop.tilt)}`
			)
		end,
	},
	{
		name = "top speed",
		run = function()
			place(205, 0, EAST, 212)
			press({ Throttle = 1 })
			local run = watch(4, function()
				return root.Position.X > 840
			end)
			local drift = root.Position.Z
			report(
				run.speed > 195 and run.tilt < 4 and math.abs(drift) < 3 and run.spin < 0.3,
				"stays straight and level near top speed",
				`{f(run.speed)} studs/s ({f(run.speed / 1.5966)} mph), drift {f(drift)}, `
					.. `tilt {f(run.tilt)}, spin {f(run.spin)}`
			)
			press({ Brake = 1 })
			local stop = watch(6, function()
				return speed() < 1
			end)
			report(
				stop.slip < 6 and math.abs(root.Position.Z) < 4 and root.Position.X < 1090,
				"brakes in a straight line from top speed",
				`stopped at x {f(root.Position.X)}, slip {f(stop.slip)}, drift {f(root.Position.Z)}`
			)
		end,
	},
	{
		name = "full lap",
		run = function()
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
		end,
	},
	{
		name = "tight turns",
		run = function()
			local path = {}
			line(path, Vector3.new(292, 0, 102), Vector3.new(470, 0, 102), 32)
			arc(path, 470, 116, 1, 14, 22)
			line(path, Vector3.new(470, 0, 130), Vector3.new(330, 0, 130), 32)
			arc(path, 330, 144, -1, 14, 22)
			line(path, Vector3.new(330, 0, 158), Vector3.new(498, 0, 158), 32)
			place(292, 102, EAST, 0)
			watch(0.5)
			local run = follow(path, 40)
			report(
				run.finished and run.worst < 6 and #run.hits == 0,
				"follows both hairpins inside the lane",
				`{f(run.time)} s, off the line by up to {f(run.worst)}, `
					.. `hit {if #run.hits > 0 then table.concat(run.hits, "; ") else "nothing"}`
			)
		end,
	},
	{
		name = "reset",
		run = function()
			flip(400, 0, EAST)
			task.wait(1.5)
			local before = tilt()
			local result = reset()
			watch(1)
			report(
				result.ok
					and before > 90
					and tilt() < 2
					and math.abs(root.Position.X - 400) < 10
					and root.CFrame.LookVector.X > 0.95,
				"rights a car on its roof, facing the same way",
				`tilt {f(before)} to {f(tilt())}, at x {f(root.Position.X)}, `
					.. `facing {f(root.CFrame.LookVector.X)}`
			)
			press({ Throttle = 1 })
			watch(1.5)
			report(speed() > 15, "can drive after a reset", `{f(speed())} studs/s`)
			task.wait(2)

			local firstReset: any = nil
			task.spawn(function()
				firstReset = RemoteClient.invoke("ResetVehicle")
			end)
			task.wait()
			local secondReset = RemoteClient.invoke("ResetVehicle")
			while not firstReset do
				task.wait()
			end
			report(
				firstReset.ok and secondReset.error == "NotDriving",
				"concurrent reset requests are serialized",
				`first {tostring(firstReset.error or "ok")}, second {tostring(
					secondReset.error or "ok"
				)}`
			)
			task.wait(1)

			-- On its side against the wall, so where it lay is no longer free.
			flip(500, -21, EAST, 0.5)
			task.wait(1.5)
			reset()
			watch(1)
			local against = touching()
			report(
				tilt() < 2 and #against == 0 and root.Position.Z > -21,
				"a car against a wall is put down clear of it",
				`z {f(root.Position.Z)}, tilt {f(tilt())}, touching {table.concat(against, ", ")}`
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
				`tilt {f(hill.tilt)}, height {f(model:GetPivot().Position.Y)}, then {f(speed())} studs/s`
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
			local isBack = waitFor(4, function()
				return math.abs(root.Position.X - 96) < 15 and math.abs(root.Position.Z) < 35
			end)
			watch(0.5)
			report(
				isBack and #touching() == 0,
				"leaving the world returns to the recovery area",
				`at {f(root.Position.X)}, {f(root.Position.Z)}`
			)
			task.wait(1)
			local isUndone = false
			for step = 1, 14 do
				model:PivotTo(CFrame.lookAlong(Vector3.new(300 + step % 2 * 500, 0, 0), EAST))
				isUndone = waitFor(0.5, function()
					return math.abs(root.Position.X - 96) < 15
				end)
				if isUndone then
					break
				end
			end
			report(isUndone, "the server undoes repeated teleports", `x {f(root.Position.X)}`)
			task.wait(1)
		end,
	},
	{
		name = "reset avoids another player's character",
		run = function()
			local target = otherPlayer()
			if not target then
				print("[DriveTest] SKIP reset character clearance: requires two Studio clients")
				return
			end
			local result =
				DriveTestControl:InvokeServer("ResetOwnCarWithBlockedPoint", target.UserId)
			report(
				type(result) == "table" and result.ok == true and result.clearOfBlocker == true,
				"reset avoids another player's character",
				type(result) == "table"
						and `reset {f(result.x)}, {f(result.y)}, {f(result.z)}; blocked {f(
							result.blockedX
						)}, {f(result.blockedY)}, {f(result.blockedZ)}`
					or tostring(result)
			)
		end,
	},
	{
		name = "leaving",
		run = function()
			if not isDriving() and not enter() then
				report(
					false,
					"re-enters before exit speed check",
					"the recovery reset ended the drive"
				)
				return
			end
			place(root.Position.X, root.Position.Z, EAST, 60)
			task.wait(0.2)
			local fast = DrivingController.leave()
			report(fast.error == "TooFast", "refused at speed", tostring(fast.error))
			local build = RemoteClient.invoke("SetBuild", {})
			report(
				build.error == "VehicleInUse",
				"no customizing while driving",
				tostring(build.error)
			)

			press({ Brake = 1 })
			watch(4, function()
				return speed() < 2
			end)
			press({})
			task.wait(0.3)
			local firstLeave: any = nil
			task.spawn(function()
				firstLeave = DrivingController.leave()
			end)
			task.wait()
			local secondLeave = RemoteClient.invoke("LeaveVehicle")
			while not firstLeave do
				task.wait()
			end
			report(
				firstLeave.ok and secondLeave.error == "NotDriving",
				"concurrent exit requests are serialized",
				`first {tostring(firstLeave.error or "ok")}, second {tostring(
					secondLeave.error or "ok"
				)}`
			)
			local left = firstLeave
			waitFor(2, function()
				return not isDriving()
			end)
			task.wait(1)
			local character = player.Character :: any
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local at = root.CFrame:PointToObjectSpace(character:GetPivot().Position)
			local feet = character:GetPivot().Position.Y - humanoid.HipHeight - 1
			report(
				left.ok and not humanoid.Sit and at.X < -3 and at.X > -8 and math.abs(feet) < 0.5,
				"stands beside the driver's door",
				`at {f(at.X)} across, {f(at.Z)} along, feet {f(feet)} above the ground`
			)
			local start = character:GetPivot().Position
			-- The walking controls would overrule this with "no key pressed".
			CharacterControls.setEnabled(false)
			humanoid:Move(-root.CFrame.RightVector)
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
			waitFor(4, function()
				return root.Anchored
			end)
			report(root.Anchored, "the empty car is parked", `anchored {root.Anchored}`)
			local idle = RemoteClient.invoke("ResetVehicle")
			report(idle.error == "NotDriving", "no reset from outside", tostring(idle.error))

			report(enter(), "can get in again", `driver {model:GetAttribute("DriverUserId")}`)
			press({ Throttle = 1 })
			watch(2)
			report(speed() > 25, "and drive again", `{f(speed())} studs/s`)

			-- Dying skips the normal way out.
			character = player.Character
			character:FindFirstChildOfClass("Humanoid").Health = 0
			local isFree = waitFor(3, function()
				return not isDriving()
			end)
			press({})
			waitFor(13, function()
				return root.Anchored
			end)
			report(isFree and root.Anchored, "dying frees and parks the car", `{root.Anchored}`)
			waitFor(10, function()
				return player.Character ~= nil and player.Character ~= character
			end)
			task.wait(2)
			local back = RemoteClient.invoke("SpawnVehicle", VEHICLE_ID)
			task.wait(0.5)
			report(
				back.ok and math.abs(root.Position.X) < 60,
				"the car can be returned to its bay",
				`x {f(root.Position.X)}, same car {model.Parent ~= nil}`
			)
			report(enter(), "and entered there", `x {f(root.Position.X)}`)
		end,
	},
	{
		name = "getting out in tight spots",
		run = function()
			if not isDriving() then
				enter()
			end
			local character = player.Character :: any
			local function leaveAt(frame: CFrame): (any, Vector3)
				press({})
				model:PivotTo(frame)
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				watch(1.5)
				local result = DrivingController.leave()
				task.wait(1)
				return result, root.CFrame:PointToObjectSpace(character:GetPivot().Position)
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
			result = DrivingController.leave()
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

			local target = otherPlayer()
			if not target then
				print("[DriveTest] SKIP exit character clearance: requires two Studio clients")
				return
			end
			enter()
			press({ Brake = 1 })
			watch(4, function()
				return math.abs(speed()) < 2
			end)
			press({})
			local heading = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
			local flat = CFrame.lookAlong(root.Position, heading)
			local side = root.Size.X / 2 + DrivingConfig.exitGap
			local candidate = flat * Vector3.new(-side, 0, 0)
			local exitGround =
				Workspace:Raycast(candidate + Vector3.yAxis * 2, Vector3.new(0, -12, 0))
			if not exitGround then
				report(
					false,
					"exit avoids another player's character",
					"no ground at the test exit"
				)
				return
			end
			local blocked = exitGround.Position + Vector3.yAxis * DrivingConfig.standHeight
			if not placeOtherPlayer(target, blocked, heading) then
				report(
					false,
					"exit avoids another player's character",
					"test blocker could not be placed"
				)
				return
			end
			local exitResult = DrivingController.leave()
			local selected = if exitResult.ok
				then Vector3.new(exitResult.value.x, exitResult.value.y, exitResult.value.z)
				else Vector3.zero
			local distance = (selected - blocked).Magnitude
			local restored = restoreOtherPlayer(target)
			report(
				exitResult.ok and distance > DrivingConfig.standWidth and restored,
				"exit avoids another player's character",
				`distance {f(distance)} studs, blocker restored {restored}`
			)
		end,
	},
}

-- Run the security-sensitive reset and exit checks first so a later physics-test failure cannot
-- prevent the multiplayer clearance checks from running.
tests = {
	tests[14], -- reset and bounds
	tests[15], -- reset clearance against another player
	tests[16], -- exit handoff and re-entry
	tests[17], -- exit clearance against another player
	tests[1],
	tests[2],
	tests[3],
	tests[4],
	tests[5],
	tests[6],
	tests[7],
	tests[8],
	tests[9],
	tests[10],
	tests[11],
	tests[12],
	tests[13],
}

local function run()
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	task.wait(4)
	local result = RemoteClient.invoke("SpawnVehicle", VEHICLE_ID)
	local folder = Workspace:WaitForChild("Vehicles")
	waitFor(5, function()
		model = folder:FindFirstChildWhichIsA("Model")
		return model ~= nil and model.PrimaryPart ~= nil
	end)
	root = model.PrimaryPart
	report(result.ok and root.Anchored, "spawns in its bay", model.Name)
	report(enter(), "the prompt puts its owner in the car", `mass {f(root.AssemblyMass)}`)

	local testsForSession = tests
	if #Players:GetPlayers() > 1 then
		-- In a multiplayer run, keep the reset/exit security cases together and skip long physics
		-- checks that do not exercise cross-player ownership or clearance.
		testsForSession = { tests[1], tests[2], tests[3], tests[4] }
	end
	for _, test in testsForSession do
		local isOk, problem = pcall(test.run)
		press({})
		if not isOk then
			report(false, test.name, tostring(problem))
		end
	end
	print(`[DriveTest] DONE: {passed} passed, {failed} failed`)
end

-- Studio test clients use -1, -2, etc. Only Player1 runs the suite to avoid competing cars.
if player.UserId > 0 or player.UserId == -1 then
	task.spawn(run)
end
