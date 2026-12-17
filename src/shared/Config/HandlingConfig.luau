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

	-- Heavier and faster than the Hoshi, with more grip.
	sports_coupe_01 = {
		mass = 1500,
		centerOfMassHeight = 1.25,
		frontWeight = 0.5,

		engine = {
			maxSpeed = 250,
			maxReverseSpeed = 40,
			acceleration = 48,
			frontDrive = 0,
			gearRatios = { 3.4, 2.15, 1.55, 1.18, 0.94, 0.76 },
			shiftSeconds = 0.16,
			idleRpm = 900,
			peakRpm = 5800,
			redlineRpm = 8000,
			throttleResponse = 3.5,
			engineBraking = 7,
		},

		brakes = {
			force = 70,
			frontBias = 0.6,
			handbrakeForce = 26,
			response = 6,
		},

		steering = {
			maxAngle = 34,
			sensitivity = 1,
			response = 4.2,
			returnResponse = 6.5,
		},

		suspension = {
			stiffness = 3.5,
			damping = 0.6,
			bumpTravel = 0.45,
			antiRoll = 0.4,
		},

		tires = {
			frontGrip = 0.39,
			rearGrip = 0.43,
			peakSlip = 7,
			slidingGrip = 0.8,
			handbrakeGrip = 0.6,
		},

		stability = {
			yawDamping = 2.2,
			airLevelling = 5,
		},
	},

	-- Four-wheel drive, with soft, long suspension and less grip.
	offroad_pickup_01 = {
		mass = 2300,
		centerOfMassHeight = 1.7,
		frontWeight = 0.54,

		engine = {
			maxSpeed = 175,
			maxReverseSpeed = 35,
			acceleration = 36,
			frontDrive = 0.5,
			gearRatios = { 3.4, 2.15, 1.55, 1.18, 0.94, 0.76 },
			shiftSeconds = 0.16,
			idleRpm = 900,
			peakRpm = 4200,
			redlineRpm = 6000,
			throttleResponse = 3.5,
			engineBraking = 7,
		},

		brakes = {
			force = 54,
			frontBias = 0.6,
			handbrakeForce = 22,
			response = 6,
		},

		steering = {
			maxAngle = 35,
			sensitivity = 1,
			response = 4.2,
			returnResponse = 6.5,
		},

		suspension = {
			stiffness = 2.6,
			damping = 0.65,
			bumpTravel = 0.8,
			antiRoll = 0.6,
		},

		tires = {
			frontGrip = 0.32,
			rearGrip = 0.36,
			peakSlip = 7,
			slidingGrip = 0.8,
			handbrakeGrip = 0.6,
		},

		stability = {
			yawDamping = 2.2,
			airLevelling = 5,
		},
	},

	-- Mid-engine: light, low and the most grip and speed. Weight sits over the rear.
	hypercar_01 = {
		mass = 1350,
		centerOfMassHeight = 1.0,
		frontWeight = 0.42,

		engine = {
			maxSpeed = 300,
			maxReverseSpeed = 40,
			acceleration = 58,
			frontDrive = 0,
			gearRatios = { 3.2, 2.1, 1.55, 1.2, 0.97, 0.8, 0.68 },
			shiftSeconds = 0.12,
			idleRpm = 950,
			peakRpm = 6800,
			redlineRpm = 9000,
			throttleResponse = 4,
			engineBraking = 7,
		},

		brakes = {
			force = 84,
			frontBias = 0.6,
			handbrakeForce = 26,
			response = 6.5,
		},

		steering = {
			maxAngle = 32,
			sensitivity = 1,
			response = 4.4,
			returnResponse = 6.8,
		},

		suspension = {
			stiffness = 4.2,
			damping = 0.65,
			bumpTravel = 0.35,
			antiRoll = 0.45,
		},

		tires = {
			frontGrip = 0.46,
			rearGrip = 0.5,
			peakSlip = 7,
			slidingGrip = 0.82,
			handbrakeGrip = 0.6,
		},

		stability = {
			yawDamping = 2.4,
			airLevelling = 5,
		},
	},

	-- Front-engine and heavy, with big torque low down and a rear that likes to step out.
	muscle_coupe_01 = {
		mass = 1650,
		centerOfMassHeight = 1.3,
		frontWeight = 0.55,

		engine = {
			maxSpeed = 270,
			maxReverseSpeed = 40,
			acceleration = 54,
			frontDrive = 0,
			gearRatios = { 3.0, 1.95, 1.42, 1.1, 0.88, 0.72 },
			shiftSeconds = 0.12,
			idleRpm = 950,
			peakRpm = 5000,
			redlineRpm = 7200,
			throttleResponse = 4,
			engineBraking = 7,
		},

		brakes = {
			force = 72,
			frontBias = 0.6,
			handbrakeForce = 30,
			response = 6.5,
		},

		steering = {
			maxAngle = 35,
			sensitivity = 1,
			response = 4.4,
			returnResponse = 6.8,
		},

		suspension = {
			stiffness = 3.4,
			damping = 0.58,
			bumpTravel = 0.45,
			antiRoll = 0.4,
		},

		tires = {
			frontGrip = 0.41,
			rearGrip = 0.42,
			peakSlip = 7,
			slidingGrip = 0.78,
			handbrakeGrip = 0.55,
		},

		stability = {
			yawDamping = 2.0,
			airLevelling = 5,
		},
	},
}

return handling
