--[[
	Turns steering input into a wheel angle. Pure calculations: no Roblox services.

	Positive steers left, as in Roblox's own rotations.
]]

local Types = require("../Types")

local SteeringModel = {}

-- Moves `current` toward `target` by at most `step`.
function SteeringModel.approach(current: number, target: number, step: number): number
	return current + math.clamp(target - current, -step, step)
end

-- Moves the steering toward the input. Letting go, or steering the other way, is quicker.
function SteeringModel.step(
	steering: Types.SteeringHandling,
	current: number,
	input: number,
	deltaTime: number
): number
	local isReturning = input * current < 0 or math.abs(input) < math.abs(current)
	local rate = if isReturning then steering.returnResponse else steering.response
	return SteeringModel.approach(current, input, rate * deltaTime)
end

--[[
	The wheel angle at full lock, in radians. At speed it is only what the tires can use: the angle
	of the tightest corner they can hold, plus the slip they need to hold it.
]]
function SteeringModel.lockAngle(
	handling: Types.HandlingDefinition,
	speed: number,
	wheelbase: number,
	gravity: number
): number
	local steering = handling.steering
	local cornering = handling.tires.frontGrip * gravity
	local corner = math.atan(wheelbase * cornering / math.max(speed * speed, 1))
	local useful = (corner + math.rad(handling.tires.peakSlip)) * steering.sensitivity
	return math.min(useful, math.rad(steering.maxAngle))
end

return SteeringModel
