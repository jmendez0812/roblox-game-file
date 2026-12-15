--[[
	The force one tire puts on the road. Pure calculations: no Roblox services.

	A tire has one budget of grip, its load times its friction, shared between driving or braking
	and cornering. Asking for more than that makes it slide.
]]

export type Contact = {
	load: number, -- force pressing the tire onto the road
	mass: number, -- share of the car's mass this tire controls
	forwardSpeed: number, -- of the road under the tire, along the wheel
	sideSpeed: number, -- and to its right
	forwardPull: number, -- acceleration from gravity along the wheel, on a slope
	sidePull: number,
	drive: number, -- force from the engine
	brake: number, -- largest force the brakes may use
	grip: number,
	sideGrip: number, -- share of `grip` available for cornering
	peakSlip: number, -- radians
	slidingGrip: number,
	deltaTime: number,
}

-- Stops a share of the remaining speed per step. All of it would overshoot, because several
-- tires act on one car.
local SIDE_STOP_SHARE = 0.5
local BRAKE_STOP_SHARE = 0.8
-- Slip angles mean nothing when nearly stopped, so below these speeds the tire simply holds.
local HOLD_SPEED = 3
local ROLL_SPEED = 9

local TireModel = {}

-- Share of the available grip used at a slip angle: rises to 1 at the peak, then falls away.
function TireModel.curve(slip: number, peakSlip: number, slidingGrip: number): number
	local amount = math.abs(slip) / peakSlip
	if amount <= 1 then
		return amount * (2 - amount)
	end
	local slide = math.clamp((amount - 1) / 3, 0, 1)
	return 1 - (1 - slidingGrip) * slide * slide * (3 - 2 * slide)
end

-- The force that would bring `speed` to a stop and hold against gravity.
local function stoppingForce(
	contact: Contact,
	speed: number,
	gravityPull: number,
	share: number
): number
	return -contact.mass * (speed * share / contact.deltaTime + gravityPull)
end

-- Returns the force along the wheel, the force to its right, and whether it is sliding.
function TireModel.solve(contact: Contact): (number, number, boolean)
	local limit = contact.grip * contact.load
	if limit <= 0 then
		return 0, 0, false
	end

	local along = contact.drive
	if contact.brake > 0 then
		local stop =
			stoppingForce(contact, contact.forwardSpeed, contact.forwardPull, BRAKE_STOP_SHARE)
		along += math.clamp(stop, -contact.brake, contact.brake)
	end

	local sideLimit = limit * contact.sideGrip
	local hold = stoppingForce(contact, contact.sideSpeed, contact.sidePull, SIDE_STOP_SHARE)
	hold = math.clamp(hold, -sideLimit, sideLimit)

	local slip = math.atan2(contact.sideSpeed, math.max(math.abs(contact.forwardSpeed), 1))
	local strength = TireModel.curve(slip, contact.peakSlip, contact.slidingGrip) * sideLimit
	local rolling = -math.sign(slip) * math.min(strength, math.abs(hold))

	local speed = math.sqrt(contact.forwardSpeed ^ 2 + contact.sideSpeed ^ 2)
	local blend = math.clamp((speed - HOLD_SPEED) / (ROLL_SPEED - HOLD_SPEED), 0, 1)
	local side = hold + (rolling - hold) * blend

	local wanted = math.sqrt(along * along + side * side)
	if wanted > limit then
		return along * limit / wanted, side * limit / wanted, true
	end
	return along, side, false
end

return TireModel
