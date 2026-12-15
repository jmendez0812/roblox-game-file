--[[
	The force of one suspension spring. Pure calculations: no Roblox services.

	`compression` is how far the wheel is above where it rests with the car standing level, so at 0
	the spring exactly carries its share of the car and the body sits at its modelled height.
]]

local Types = require("../Types")

-- The bump stop is this much stiffer than the spring.
local BUMP_STOP = 4
-- Keeps a hard landing from throwing the car back up.
local MAX_LOAD = 5

local SuspensionModel = {}

-- Spring rate for `mass`, in force per stud.
function SuspensionModel.rate(suspension: Types.SuspensionHandling, mass: number): number
	return mass * (2 * math.pi * suspension.stiffness) ^ 2
end

-- How far the wheel can drop before its spring is fully extended.
function SuspensionModel.droop(suspension: Types.SuspensionHandling, gravity: number): number
	return gravity / SuspensionModel.rate(suspension, 1)
end

--[[
	`closingSpeed` is how fast the body moves toward the ground, and `rollDifference` how much more
	this wheel is compressed than the one across from it.
]]
function SuspensionModel.force(
	suspension: Types.SuspensionHandling,
	mass: number,
	gravity: number,
	compression: number,
	closingSpeed: number,
	rollDifference: number
): number
	local rate = SuspensionModel.rate(suspension, mass)
	local damper = 2 * suspension.damping * mass * 2 * math.pi * suspension.stiffness
	local bump = math.max(compression - suspension.bumpTravel, 0)
	local force = mass * gravity
		+ rate * (compression + BUMP_STOP * bump + suspension.antiRoll * rollDifference)
		+ damper * closingSpeed
	return math.clamp(force, 0, MAX_LOAD * mass * gravity)
end

return SuspensionModel
