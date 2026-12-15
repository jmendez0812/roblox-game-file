--[[
	Pedals, engine and automatic gearbox. Pure calculations: no Roblox services.

	Speed is along the car's nose, negative when rolling backward. Results are accelerations, so
	they do not depend on the car's mass.
]]

local Types = require("../Types")

export type Pedals = { direction: number, throttle: number, brake: number }
export type State = { gear: number, rpm: number, shiftTime: number }

-- Below this the car counts as standing still when choosing between braking and reversing.
local STANDSTILL = 2
-- The car holds itself below this speed when no pedal is pressed.
local HOLD_SPEED = 1.5
local ROLLING_RESISTANCE = 1.5
local IDLE_TORQUE = 0.6
local REDLINE_TORQUE = 0.82
-- How far past the redline the engine can go before it stops pulling.
local LIMITER_RPM = 250
local CLUTCH_RPM = 2600
local RPM_SMOOTHING = 14
local FULL_THROTTLE_SHIFT = 0.96
local LIGHT_THROTTLE_SHIFT = 0.5
local SHIFT_TORQUE = 0.15

local Powertrain = {}

function Powertrain.new(engine: Types.EngineHandling): State
	return { gear = 1, rpm = engine.idleRpm, shiftTime = 0 }
end

-- W accelerates and S brakes, then reverses once stopped. While reversing they swap.
function Powertrain.readPedals(
	direction: number,
	forward: number,
	backward: number,
	speed: number
): Pedals
	if forward > 0 and speed > -STANDSTILL then
		direction = 1
	elseif backward > 0 and forward == 0 and speed < STANDSTILL then
		direction = -1
	end

	local throttle = if direction > 0 then forward else backward
	local brake = if direction > 0 then backward else forward
	if throttle == 0 and brake == 0 and math.abs(speed) < HOLD_SPEED then
		brake = 1
	end
	return { direction = direction, throttle = throttle, brake = brake }
end

-- The share of peak torque available, from 0 to 1.
function Powertrain.torque(engine: Types.EngineHandling, rpm: number): number
	if rpm <= engine.peakRpm then
		local climb = math.clamp(rpm / engine.peakRpm, 0, 1)
		return IDLE_TORQUE + (1 - IDLE_TORQUE) * math.sin(climb * math.pi / 2)
	end
	local fall = (rpm - engine.peakRpm) / (engine.redlineRpm - engine.peakRpm)
	local torque = 1 - (1 - REDLINE_TORQUE) * math.min(fall, 1) ^ 2
	local over = math.max(rpm - engine.redlineRpm, 0) / LIMITER_RPM
	return torque * math.clamp(1 - over, 0, 1)
end

local function ratioOf(engine: Types.EngineHandling, gear: number, direction: number): number
	return engine.gearRatios[if direction > 0 then gear else 1]
end

-- Engine speed with the clutch closed. Top gear reaches the redline just past the top speed.
function Powertrain.rpmAt(
	engine: Types.EngineHandling,
	speed: number,
	gear: number,
	direction: number
): number
	local ratios = engine.gearRatios
	local ratio = ratioOf(engine, gear, direction) / ratios[#ratios]
	return math.abs(speed) / engine.maxSpeed * 0.98 * engine.redlineRpm * ratio
end

local function pull(
	engine: Types.EngineHandling,
	rpm: number,
	gear: number,
	direction: number
): number
	return engine.acceleration
		* Powertrain.torque(engine, rpm)
		* ratioOf(engine, gear, direction)
		/ engine.gearRatios[1]
end

-- Deceleration from air and rolling, set so the engine can just hold `maxSpeed`.
function Powertrain.resistance(engine: Types.EngineHandling, speed: number): number
	local top = #engine.gearRatios
	local available = pull(engine, Powertrain.rpmAt(engine, engine.maxSpeed, top, 1), top, 1)
	local fraction = math.abs(speed) / engine.maxSpeed
	return math.min(math.abs(speed), ROLLING_RESISTANCE)
		+ math.max(available - ROLLING_RESISTANCE, 0) * fraction ^ 2
end

local function chooseGear(
	engine: Types.EngineHandling,
	state: State,
	speed: number,
	throttle: number
)
	local rpm = Powertrain.rpmAt(engine, speed, state.gear, 1)
	local shiftUp = engine.redlineRpm
		* (LIGHT_THROTTLE_SHIFT + (FULL_THROTTLE_SHIFT - LIGHT_THROTTLE_SHIFT) * throttle)

	if rpm > shiftUp and state.gear < #engine.gearRatios then
		state.gear += 1
		state.shiftTime = engine.shiftSeconds
	elseif state.gear > 1 then
		-- Only drop a gear if the engine would not immediately ask to go back up.
		local lower = Powertrain.rpmAt(engine, speed, state.gear - 1, 1)
		if lower < shiftUp * 0.8 then
			state.gear -= 1
			state.shiftTime = engine.shiftSeconds
		end
	end
end

-- Advances the gearbox and returns the drive acceleration along the nose.
function Powertrain.step(
	engine: Types.EngineHandling,
	state: State,
	pedals: Pedals,
	speed: number,
	deltaTime: number
): number
	local direction, throttle = pedals.direction, pedals.throttle
	state.shiftTime = math.max(state.shiftTime - deltaTime, 0)
	if direction < 0 then
		state.gear = 1
	elseif state.shiftTime == 0 then
		chooseGear(engine, state, speed, throttle)
	end

	local wheelRpm = Powertrain.rpmAt(engine, speed, state.gear, direction)
	-- The clutch slips when pulling away, so the engine never drops below idle.
	local clutchRpm = engine.idleRpm + CLUTCH_RPM * throttle
	local rpm = math.max(wheelRpm, clutchRpm)
	local blend = 1 - math.exp(-RPM_SMOOTHING * deltaTime)
	state.rpm += (math.min(rpm, engine.redlineRpm) - state.rpm) * blend

	if direction < 0 and -speed > engine.maxReverseSpeed then
		throttle = 0
	end
	local drive = pull(engine, rpm, state.gear, direction) * throttle
	if state.shiftTime > 0 then
		drive *= SHIFT_TORQUE
	end
	-- Lifting off slows the car gently, without ever pushing it the other way.
	local slowing = engine.engineBraking * (1 - throttle) * math.clamp(speed / 10, -1, 1)
	return drive * direction - slowing
end

-- Extra acceleration along the nose that helps a slow car up a steep ramp. `slopePull` is gravity's
-- acceleration along the nose, so it is negative when the car points uphill.
function Powertrain.climbAssist(
	pedals: Pedals,
	slopePull: number,
	speed: number,
	share: number,
	fadeSpeed: number
): number
	if slopePull * pedals.direction >= 0 then
		return 0
	end
	local fade = math.clamp(1 - math.abs(speed) / fadeSpeed, 0, 1)
	return -slopePull * share * pedals.throttle * fade
end

-- What the dashboard shows.
function Powertrain.label(pedals: Pedals, speed: number, handbrake: boolean): string
	if math.abs(speed) < HOLD_SPEED and pedals.throttle == 0 then
		return if handbrake then "P" else "N"
	end
	return if pedals.direction > 0 then "D" else "R"
end

return Powertrain
