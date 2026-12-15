--[[
	How each vehicle drives. This is the only place driving numbers live.

	A vehicle without an entry can be shown and customized, but not driven. To add one, copy an
	entry and change it: a truck wants more mass, a higher center of mass and softer, longer
	suspension; a supercar wants more grip and acceleration.

	Distances are in studs, and a stud is 0.28 m. Forces are written as accelerations in studs per
	second squared, so changing `mass` changes what happens in a crash and nothing else. For scale,
	60 mph is 96 studs per second.
]]

local Types = require("../Types")

local handling: { [string]: Types.HandlingDefinition } = {
	tuner_coupe_01 = {
		mass = 1200,
		centerOfMassHeight = 1.25,
		frontWeight = 0.52,

		engine = {
			maxSpeed = 215, -- 135 mph
			maxReverseSpeed = 40, -- 25 mph
			acceleration = 42, -- in first gear, where the engine pulls hardest
			frontDrive = 0, -- 0 drives the rear wheels, 1 the front, 0.5 all four
			gearRatios = { 3.4, 2.15, 1.55, 1.18, 0.94, 0.76 },
			shiftSeconds = 0.16,
			idleRpm = 900,
			peakRpm = 5200,
			redlineRpm = 7600,
			throttleResponse = 3.5, -- pedal travel per second
			engineBraking = 7,
		},

		brakes = {
			force = 62,
			frontBias = 0.6,
			handbrakeForce = 26, -- rear wheels only. More than their grip would spin the car
			response = 6, -- pedal travel per second
		},

		steering = {
			maxAngle = 36, -- degrees, when slow
			sensitivity = 1, -- how much of the tires' grip full lock asks for at speed
			response = 4.2, -- steering travel per second when turning in
			returnResponse = 6.5, -- and when letting go
		},

		suspension = {
			stiffness = 3.4, -- bounces per second. Higher is firmer
			damping = 0.6, -- 1 settles without any bounce
			bumpTravel = 0.45,
			antiRoll = 0.4,
		},

		tires = {
			frontGrip = 0.35, -- friction coefficient. Roblox gravity is strong, so these look low
			rearGrip = 0.39, -- more than the front, so the nose runs wide before the tail slides
			peakSlip = 7, -- degrees at which a tire grips best
			slidingGrip = 0.8, -- share of grip left in a full slide
			handbrakeGrip = 0.6, -- share of the rear's sideways grip left with the handbrake on
		},

		stability = {
			yawDamping = 2.2, -- how firmly a slide is calmed
			airLevelling = 5, -- how firmly the car stays level in the air
		},
	},
}

return handling
