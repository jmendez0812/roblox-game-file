--[[
	Temporary handling changes made from the developer panel. Values multiply a car's normal numbers
	and are stored as attributes on that one car, so HandlingConfig never changes and the next car
	starts from normal again.
]]

local DevToolsConfig = require("../Config/DevToolsConfig")
local Types = require("../Types")

export type Values = { [string]: number }

local ATTRIBUTE_PREFIX = "DevTuning_"
-- Outside these the physics stops working: the same limits as ConfigValidator.
local MAX_STIFFNESS, MAX_DAMPING, MAX_STEER_ANGLE = 5, 1, 60

local TuningRules = {}

function TuningRules.find(key: unknown): DevToolsConfig.Tunable?
	for _, tunable in DevToolsConfig.tunables do
		if tunable.key == key then
			return tunable
		end
	end
	return nil
end

-- The value moved inside the tunable's limits, or nil if it is not a usable number.
function TuningRules.clamp(tunable: DevToolsConfig.Tunable, value: unknown): number?
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	-- Two decimals, so a slider can return to exactly 1.
	return math.round(math.clamp(value, tunable.min, tunable.max) * 100) / 100
end

function TuningRules.attribute(key: string): string
	return ATTRIBUTE_PREFIX .. key
end

function TuningRules.isAttribute(name: string): boolean
	return string.sub(name, 1, #ATTRIBUTE_PREFIX) == ATTRIBUTE_PREFIX
end

-- Reads one car's values. `get` returns an attribute's value; anything unusable counts as normal.
function TuningRules.read(get: (name: string) -> unknown): Values
	local values: Values = {}
	for _, tunable in DevToolsConfig.tunables do
		if not tunable.isShared then
			local value = TuningRules.clamp(tunable, get(TuningRules.attribute(tunable.key)))
			values[tunable.key] = value or 1
		end
	end
	return values
end

-- A changed copy of `handling`. The original is never touched.
function TuningRules.apply(
	handling: Types.HandlingDefinition,
	values: Values
): Types.HandlingDefinition
	local tuned = table.clone(handling)
	tuned.engine = table.clone(handling.engine)
	tuned.brakes = table.clone(handling.brakes)
	tuned.tires = table.clone(handling.tires)
	tuned.suspension = table.clone(handling.suspension)
	tuned.steering = table.clone(handling.steering)

	local function scale(key: string): number
		return values[key] or 1
	end
	tuned.engine.maxSpeed *= scale("topSpeed")
	tuned.engine.acceleration *= scale("acceleration")
	tuned.brakes.force *= scale("brakes")
	tuned.tires.frontGrip *= scale("grip")
	tuned.tires.rearGrip *= scale("grip")
	tuned.suspension.stiffness =
		math.min(handling.suspension.stiffness * scale("stiffness"), MAX_STIFFNESS)
	tuned.suspension.damping = math.min(handling.suspension.damping * scale("damping"), MAX_DAMPING)
	tuned.steering.maxAngle =
		math.min(handling.steering.maxAngle * scale("steering"), MAX_STEER_ANGLE)
	return tuned
end

return TuningRules
