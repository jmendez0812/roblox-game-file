--[[
	Drives the player's car around the garage: up the lifts, through the doors, out to the track.

	The server's tests say where to start and which way to go. The car gets there with the toolkit's
	own teleport, so these tests cover that too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Car = require("./Car")
local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)

local FLAT = Vector3.new(1, 0, 1)
-- How far from the wanted spot the teleport may put the car before a test would mean nothing.
local START_REACH = 5
local SLOW_DISTANCE = 8
-- A car counts as settled once it has stopped rocking for this long, and is measured after this at most.
local SETTLED_SECONDS, SETTLE_LIMIT = 0.5, 3
-- Below these the car is not rocking: radians and studs a second.
local STILL_TURN, STILL_RISE = 0.05, 0.1
local f = Car.format

local GarageDriving = {}

local function teleport(at: Vector3, heading: Vector3): (boolean, string)
	assert(PlaceRules.isUsable(at.X), "a test asked for an impossible place")
	local result = Car.invoke("DevCommand", "teleport", {
		x = at.X,
		y = at.Y + 1,
		z = at.Z,
		yaw = math.deg(math.atan2(-heading.X, -heading.Z)),
		withCar = true,
	})
	if not result.ok then
		return false, result.error
	end
	Car.waitUntil(3, function()
		return not Car.root.Anchored
	end)
	Car.watch(0.4)
	local away = ((Car.root.Position - at) * FLAT).Magnitude
	return away < START_REACH, `{f(away)} studs away`
end

local function describe(seen: any): string
	if seen.stuckAt then
		return `stuck at {seen.stuckAt}`
	end
	local hits = if #seen.hits > 0 then table.concat(seen.hits, "; ") else "nothing"
	return `{f(seen.time)} s, tilt {f(seen.tilt)}, {f(seen.aside)} off the line, hit {hits}`
end

-- A straight line that ends on `to`, slowly, so the car stops there and not somewhere near it.
local function approach(to: Vector3): { Car.Point }
	local path: { Car.Point } = {}
	local from = Car.root.Position
	local last = to + ((from - to) * FLAT).Unit * SLOW_DISTANCE
	Car.line(path, from, last, 10)
	Car.line(path, last, to, 6)
	table.insert(path, { at = to, speed = 6 })
	return path
end

-- Waits until the car stops rocking on its suspension. A stop, in reverse above all, can leave it
-- bouncing for a few seconds, standing still but tilted, so a fixed wait sometimes measures the bounce.
local function settle()
	local stillSince = os.clock()
	Car.watch(SETTLE_LIMIT, function()
		local isStill = Car.root.AssemblyAngularVelocity.Magnitude < STILL_TURN
			and math.abs(Car.root.AssemblyLinearVelocity.Y) < STILL_RISE
		if not isStill then
			stillSince = os.clock()
		end
		return os.clock() - stillSince >= SETTLED_SECONDS
	end)
end

-- Up onto a lift, dyno or rack from `from`, a stop on top, and back down the same way.
-- { label, from, center, deck, isReverse? }
function GarageDriving.climb(test: any, options: any)
	local from, center = options.from, options.center
	local toward = ((center - from) * FLAT).Unit
	local facing = if options.isReverse then -toward else toward
	local isThere, where = teleport(from, facing)
	test.need(isThere, `{options.label}: there is room to start: {where}`)

	local climb = Car.follow(approach(center), 15, options.isReverse)
	Car.stop()
	-- Braking dips the nose. Measure once the car is level again.
	settle()
	local height = Car.model:GetPivot().Position.Y - from.Y
	local isUp = climb.finished and height > options.deck - 0.3
	local past = (Car.root.Position - center):Dot(toward)
	test.need(
		isUp,
		`{options.label}: drives up: height {f(height)}, {f(past)} past the middle, {describe(climb)}`
	)
	test.check(Car.tilt() < 5, `{options.label}: stands level on top: tilt {f(Car.tilt())}`)

	local descent = Car.follow(approach(from), 15, not options.isReverse)
	Car.stop()
	height = Car.model:GetPivot().Position.Y - from.Y
	test.check(
		descent.finished and math.abs(height) < 0.3,
		`{options.label}: drives back down: height {f(height)}, {describe(descent)}`
	)
end

-- Through a list of points without touching anything. { label, points, speed, seconds, heading? }
function GarageDriving.route(test: any, options: any)
	local points: { Vector3 } = options.points
	local isThere, where = teleport(points[1], ((points[2] - points[1]) * FLAT).Unit)
	test.need(isThere, `{options.label}: there is room to start: {where}`)
	local path: { Car.Point } = {}
	for index = 1, #points - 1 do
		Car.line(path, points[index], points[index + 1], options.speed)
	end
	local seen = Car.follow(path, options.seconds)
	Car.stop()
	local isGood = seen.finished and #seen.hits == 0
	test.check(isGood, `{options.label}: {describe(seen)}`)
end

-- Straight out of the bay the car stands in. { label, distance }
function GarageDriving.leaveBay(test: any, options: any)
	local start = Car.root.Position
	local path: { Car.Point } = {}
	Car.line(path, start, start + Car.root.CFrame.LookVector * FLAT * options.distance, 12)
	local seen = Car.follow(path, 8)
	Car.stop()
	test.check(seen.finished and #seen.hits == 0, `{options.label}: {describe(seen)}`)
end

-- Turns the car over somewhere awkward, resets it, and drives off. { label, at, heading, roll }
function GarageDriving.recover(test: any, options: any)
	local isThere, where = teleport(options.at, options.heading)
	test.need(isThere, `{options.label}: there is room to start: {where}`)
	local frame = CFrame.lookAlong(options.at + Vector3.yAxis * 4, options.heading)
		* CFrame.new(options.shift, 0, 0)
	Car.model:PivotTo(frame * CFrame.Angles(0, 0, math.pi * options.roll))
	Car.root.AssemblyLinearVelocity = Vector3.zero
	Car.root.AssemblyAngularVelocity = Vector3.zero
	if options.isHeld then
		-- Until the server has seen it there. A low car would fall back on its wheels first.
		local held = Car.model:GetPivot()
		Car.watch(1, function()
			Car.model:PivotTo(held)
			Car.root.AssemblyLinearVelocity = Vector3.zero
			Car.root.AssemblyAngularVelocity = Vector3.zero
			return false
		end)
	else
		Car.watch(1.5)
	end
	local before = Car.tilt()
	test.check(before > 15, `{options.label}: it lies at {f(before)} degrees`)
	local result = Car.reset()
	Car.watch(1)
	local against = Car.touching()
	test.check(
		result.ok and Car.tilt() < 6 and #against == 0,
		`{options.label}: reset {result.error or "done"}, now at {f(Car.tilt())} degrees, touching `
			.. `{if #against > 0 then table.concat(against, ", ") else "nothing"}`
	)
	local start = Car.root.Position
	Car.press({ Throttle = 1 })
	Car.watch(1)
	local forward = (Car.root.Position - start).Magnitude
	Car.press({ Brake = 1 })
	Car.watch(2)
	Car.press({})
	local moved = math.max(forward, (Car.root.Position - start).Magnitude)
	test.check(moved > 3, `{options.label}: can move afterwards: {f(moved)} studs`)
	task.wait(1)
end

-- What the driver's own client makes of driving, for tests that watch from elsewhere.
function GarageDriving.drive(test: any, options: any)
	local start = Car.root.Position
	Car.press({ Throttle = 1 })
	local steps = {}
	for _ = 1, 8 do
		Car.watch(options.seconds / 8)
		table.insert(steps, f((Car.root.Position - start).Magnitude))
	end
	print(`[StudioTest] driver: {table.concat(steps, " ")}`)
	local moved = (Car.root.Position - start).Magnitude
	local against = table.concat(Car.touching(), ", ")
	test.check(
		moved > 10,
		`the driver moves {f(moved)} studs: speed {f(Car.speed())}, driving {Car.isDriving()}, `
			.. `parked {Car.root.Anchored}, touching {against}`
	)
	Car.press({})
end

-- Whether this client sees another player's car move. { carName, seconds }
function GarageDriving.seesMoving(test: any, options: any)
	local other = Workspace.Vehicles:WaitForChild(options.carName, 5)
	test.need(other ~= nil, "the other player's car is here")
	local start = other:GetPivot().Position
	local steps = {}
	for _ = 1, 8 do
		task.wait(options.seconds / 8)
		table.insert(steps, f((other:GetPivot().Position - start).Magnitude))
	end
	local moved = (other:GetPivot().Position - start).Magnitude
	test.check(
		moved > 10,
		`the other player's car moves on this screen: {table.concat(steps, " ")} studs`
	)
end

return GarageDriving
