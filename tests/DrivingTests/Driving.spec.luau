--[[
	Drives the Hoshi RS's real configuration on paper: in a straight line, and on a flat plane with
	a simple car that can slide and spin. Studio still has to confirm the same on real physics.
]]

local DriveRules = require("../../src/shared/Driving/DriveRules")
local DrivingConfig = require("../../src/shared/Config/DrivingConfig")
local HandlingConfig = require("../../src/shared/Config/HandlingConfig")
local Powertrain = require("../../src/shared/Driving/Powertrain")
local SteeringModel = require("../../src/shared/Driving/SteeringModel")
local SuspensionModel = require("../../src/shared/Driving/SuspensionModel")
local TestKit = require("../TestKit")
local TireModel = require("../../src/shared/Driving/TireModel")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")

local GRAVITY = 196.2
local STEP = 1 / 60
local car = HandlingConfig.tuner_coupe_01
local wheelbase = VehicleConfig.tuner_coupe_01.dimensions.wheelbase

local function inRange(value: number, low: number, high: number, name: string)
	TestKit.isTrue(value >= low and value <= high, `{name} is {value}, wanted {low} to {high}`)
end

local function vector(x: number, y: number, z: number): any
	return { X = x, Y = y, Z = z }
end

type Input = { forward: number, backward: number, steer: number, handbrake: boolean }
local function input(forward: number, backward: number, steer: number, handbrake: boolean?): Input
	return { forward = forward, backward = backward, steer = steer, handbrake = handbrake == true }
end

-- A car on a flat plane with one front and one rear tire. `slide` is speed to its right.
local function newCar(speed: number): any
	return {
		speed = speed,
		slide = 0,
		yaw = 0, -- turning speed, positive to the left
		heading = 0,
		steer = 0,
		direction = 1,
		gearbox = Powertrain.new(car.engine),
	}
end

local function drive(state: any, controls: Input, seconds: number, each: ((any) -> ())?)
	local mass, inertia = car.mass, car.mass * (5 ^ 2 + 12 ^ 2) / 12
	local frontArm = wheelbase * (1 - car.frontWeight)
	local rearArm = wheelbase * car.frontWeight

	for _ = 1, math.round(seconds / STEP) do
		local pedals =
			Powertrain.readPedals(state.direction, controls.forward, controls.backward, state.speed)
		state.direction = pedals.direction
		local engine = Powertrain.step(car.engine, state.gearbox, pedals, state.speed, STEP)
		state.steer = SteeringModel.step(car.steering, state.steer, controls.steer, STEP)
		local angle = state.steer
			* SteeringModel.lockAngle(car, math.abs(state.speed), wheelbase, GRAVITY)

		local along, across, turn = 0, 0, 0
		for _, isFront in { true, false } do
			local arm = if isFront then frontArm else -rearArm
			local wheelAngle = if isFront then angle else 0
			local sin, cos = math.sin(wheelAngle), math.cos(wheelAngle)
			-- Turning left carries the nose to the left.
			local side = state.slide - state.yaw * arm
			local share = if isFront then car.frontWeight else 1 - car.frontWeight
			local isLocked = controls.handbrake and not isFront
			local bias = if isFront then car.brakes.frontBias else 1 - car.brakes.frontBias
			local brake = pedals.brake * car.brakes.force * bias
				+ (if isLocked then car.brakes.handbrakeForce else 0)
			local x, y = TireModel.solve({
				load = mass * share * GRAVITY,
				mass = mass * share,
				forwardSpeed = state.speed * cos - side * sin,
				sideSpeed = side * cos + state.speed * sin,
				forwardPull = 0,
				sidePull = 0,
				drive = if isFront or isLocked then 0 else engine * mass,
				brake = brake * mass,
				grip = if isFront then car.tires.frontGrip else car.tires.rearGrip,
				sideGrip = if isLocked then car.tires.handbrakeGrip else 1,
				peakSlip = math.rad(car.tires.peakSlip),
				slidingGrip = car.tires.slidingGrip,
				deltaTime = STEP,
			})
			along += x * cos + y * sin
			local push = y * cos - x * sin
			across += push
			turn -= push * arm
		end
		along -= Powertrain.resistance(car.engine, state.speed) * mass * math.sign(state.speed)

		local speed, slide = state.speed, state.slide
		state.speed += (along / mass - state.yaw * slide) * STEP
		state.slide += (across / mass + state.yaw * speed) * STEP
		state.yaw += turn / inertia * STEP
		state.heading += state.yaw * STEP
		if each then
			each(state)
		end
	end
end

local function slipOf(state: any): number
	return math.abs(math.deg(math.atan2(state.slide, math.abs(state.speed))))
end

return {
	{
		name = "0 to 60 mph takes about five seconds, and the car reaches its top speed",
		run = function()
			local state, time, sixty = newCar(0), 0, nil
			drive(state, input(1, 0, 0), 60, function()
				time += STEP
				if not sixty and DriveRules.toMph(state.speed) >= 60 then
					sixty = time
				end
			end)
			inRange(sixty or 99, 3.5, 6, "0 to 60 mph")
			inRange(
				state.speed,
				car.engine.maxSpeed * 0.96,
				car.engine.maxSpeed * 1.01,
				"top speed"
			)
			TestKit.equal(state.gearbox.gear, #car.engine.gearRatios, "gear")
			TestKit.isTrue(
				state.gearbox.rpm <= car.engine.redlineRpm,
				"rpm stays below the redline"
			)
		end,
	},
	{
		name = "braking stops the car from 60 mph, then reverses it",
		run = function()
			local state, distance = newCar(96), 0
			drive(state, input(0, 1, 0), 2, function()
				distance += math.max(state.speed, 0) * STEP
			end)
			inRange(distance, 50, 110, "braking distance")
			drive(state, input(0, 1, 0), 8)
			local top = -car.engine.maxReverseSpeed
			inRange(state.speed, top - 3, top + 6, "reverse speed")
			TestKit.equal(state.direction, -1, "direction")
			drive(state, input(1, 0, 0), 3)
			TestKit.isTrue(state.speed > 5, "W brakes out of reverse and drives on")
		end,
	},
	{
		name = "gears never hunt up and down at a steady speed",
		run = function()
			for speed = 5, 210, 5 do
				local gearbox = Powertrain.new(car.engine)
				local pedals = { direction = 1, throttle = 0.4, brake = 0 }
				for _ = 1, 300 do
					Powertrain.step(car.engine, gearbox, pedals, speed, STEP)
				end
				local settled = gearbox.gear
				for _ = 1, 300 do
					Powertrain.step(car.engine, gearbox, pedals, speed, STEP)
					TestKit.equal(gearbox.gear, settled, `gear at {speed} studs per second`)
				end
			end
		end,
	},
	{
		name = "full steering turns the right way and never spins the car, at any speed",
		run = function()
			for _, speed in { 10, 30, 60, 96, 140, 200 } do
				for _, side in { 1, -1 } do
					local state, worst = newCar(speed), 0
					drive(state, input(0.6, 0, side), 4, function()
						if math.abs(state.speed) > 12 then
							worst = math.max(worst, slipOf(state))
						end
					end)
					TestKit.isTrue(state.heading * side > 0.3, `turns toward {side} from {speed}`)
					TestKit.isTrue(worst < 20, `slides {worst} degrees from {speed}`)
				end
			end
		end,
	},
	{
		name = "full throttle out of a corner, and a sudden swerve, can be recovered",
		run = function()
			local state = newCar(50)
			drive(state, input(1, 0, 1), 3)
			TestKit.isTrue(slipOf(state) < 25, `slides {slipOf(state)} degrees under power`)

			state = newCar(110)
			drive(state, input(0, 0, 1), 0.5)
			drive(state, input(0, 0, -1), 0.7)
			drive(state, input(0, 0, 0), 1.5)
			TestKit.isTrue(slipOf(state) < 4, `still sliding {slipOf(state)} degrees`)
			TestKit.isTrue(math.abs(state.yaw) < 0.1, `still turning at {state.yaw}`)
		end,
	},
	{
		name = "the handbrake swings the tail out and stops the car",
		run = function()
			local state = newCar(60)
			drive(state, input(0, 0, 1), 0.3)
			drive(state, input(0, 0, 1, true), 0.8)
			TestKit.isTrue(slipOf(state) > 12, `only slides {slipOf(state)} degrees`)
			drive(state, input(0, 0, 0, true), 6)
			TestKit.isTrue(math.abs(state.speed) < 0.5, `still moving at {state.speed}`)
			local pedals = Powertrain.readPedals(1, 0, 0, state.speed)
			TestKit.equal(Powertrain.label(pedals, state.speed, true), "P")
			TestKit.equal(Powertrain.label(pedals, state.speed, false), "N")
		end,
	},
	{
		name = "springs settle at the modelled height, even at 25 frames per second",
		run = function()
			for _, rate in { 25, 60, 240 } do
				-- `height` is how far the body is above rest.
				local height, speed, lowest = 1.5, 0, 0
				for _ = 1, rate * 3 do
					local force =
						SuspensionModel.force(car.suspension, 1, GRAVITY, -height, -speed, 0)
					if height > SuspensionModel.droop(car.suspension, GRAVITY) then
						force = 0
					end
					speed += (force - GRAVITY) / rate
					height += speed / rate
					lowest = math.min(lowest, height)
				end
				inRange(height, -0.01, 0.01, `height at {rate} fps`)
				inRange(speed, -0.1, 0.1, `speed at {rate} fps`)
				TestKit.isTrue(lowest > -1.1, `bottoms out at {lowest} at {rate} fps`)
			end
		end,
	},
	{
		name = "a braked tire holds still on a slope",
		run = function()
			local along, side = TireModel.solve({
				load = 1000,
				mass = 10,
				forwardSpeed = 0,
				sideSpeed = 0,
				forwardPull = 12,
				sidePull = -9,
				drive = 0,
				brake = 400,
				grip = 0.4,
				sideGrip = 1,
				peakSlip = 0.1,
				slidingGrip = 0.8,
				deltaTime = STEP,
			})
			TestKit.equal(along, -120, "along")
			TestKit.equal(side, 90, "side")
		end,
	},
	{
		name = "every car can pull away up the steepest garage ramp, with no help at speed",
		run = function()
			-- The alignment rack rises 2.5 over 5 studs. Only the front axle is on the ramp.
			local slope = 0.5
			local function assist(direction: number, slopePull: number, speed: number): number
				local pedals = { direction = direction, throttle = 1, brake = 0 }
				return Powertrain.climbAssist(
					pedals,
					slopePull,
					speed,
					DrivingConfig.climbAssist,
					DrivingConfig.climbAssistSpeed
				)
			end
			for id, handling in HandlingConfig do
				local pedals = { direction = 1, throttle = 1, brake = 0 }
				local engine = handling.engine
				local pull = Powertrain.step(engine, Powertrain.new(engine), pedals, 0, STEP)
				local driven = handling.frontWeight * engine.frontDrive
					+ (1 - handling.frontWeight) * (1 - engine.frontDrive)
				local available = math.min(pull, handling.tires.frontGrip * GRAVITY * driven)
				local against = slope * GRAVITY * handling.frontWeight
				local help = assist(1, -slope * GRAVITY, 0) * handling.frontWeight
				TestKit.isTrue(available + help > against * 1.1, `{id} climbs`)
			end
			TestKit.equal(assist(1, 50, 0), 0, "downhill")
			TestKit.equal(assist(-1, -50, 0), 0, "reversing downhill")
			TestKit.isTrue(assist(-1, 50, 0) < 0, "reversing uphill")
			TestKit.equal(assist(1, -50, DrivingConfig.climbAssistSpeed), 0, "at speed")
		end,
	},
	{
		name = "movement checks bound speed, displacement and vertical jumps",
		run = function()
			local bounds = { minX = -10, maxX = 10, minY = -10, maxY = 10, minZ = -10, maxZ = 10 }
			TestKit.equal(DriveRules.isInside(bounds, 0, 0, 0), true)
			TestKit.equal(DriveRules.isInside(bounds, 0, -11, 0), false)
			TestKit.equal(DriveRules.isInside(bounds, 0 / 0, 0, 0), false)

			local function plausible(
				displacement: Vector3,
				velocity: Vector3,
				seconds: number
			): boolean
				return DriveRules.isPlausibleMove(
					displacement,
					velocity,
					seconds,
					215,
					DrivingConfig.movementSpeedFactor,
					DrivingConfig.movementSpeedMargin,
					DrivingConfig.movementDistanceSlack,
					DrivingConfig.maxVerticalSpeed,
					DrivingConfig.verticalDistanceSlack
				)
			end

			TestKit.equal(plausible(vector(100, 0, 0), vector(200, 0, 0), 0.5), true)
			TestKit.equal(plausible(vector(130, 0, 0), vector(0, 0, 0), 0.5), false)
			TestKit.equal(plausible(vector(0, 20, 0), vector(0, 0, 0), 0.5), true)
			TestKit.equal(plausible(vector(0, 32, 0), vector(0, 0, 0), 0.5), false)
			TestKit.equal(plausible(vector(0, 0, 0), vector(0, 51, 0), 0.5), false)
			TestKit.equal(plausible(vector(0, 0, 0), vector(0, -50, 0), 0.5), true)
			TestKit.equal(plausible(vector(0, 0, 0), vector(240, 0, 0), 0.5), false)
			TestKit.equal(plausible(vector(0 / 0, 0, 0), vector(0, 0, 0), 0.5), false)
		end,
	},
	{
		name = "reset hold grows with latency and stays capped",
		run = function()
			local base = DrivingConfig.resetHoldBaseSeconds
			local multiplier = DrivingConfig.resetHoldPingMultiplier
			local maximum = DrivingConfig.resetHoldMaxSeconds
			TestKit.equal(DriveRules.resetHoldSeconds(0, base, multiplier, maximum), base)
			TestKit.equal(DriveRules.resetHoldSeconds(0.5, base, multiplier, maximum), 2.25)
			TestKit.equal(DriveRules.resetHoldSeconds(10, base, multiplier, maximum), maximum)
		end,
	},
	{
		name = "speed is shown in real miles per hour",
		run = function()
			inRange(DriveRules.toMph(96), 59.5, 60.5, "96 studs per second")
			inRange(DriveRules.toMph(-96), 59.5, 60.5, "reversing")
		end,
	},
}
