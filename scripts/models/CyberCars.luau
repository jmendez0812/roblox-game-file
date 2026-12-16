--[[
	The cyber cars (art/cars): Hyperion Zero and Valkyrie GT, ready to go into the catalogue.

	They are kept here, outside src, because the game refuses a catalogue entry without a model:
	scripts/place/PlaceCheck needs every vehicle's model in the place, and VehicleService will not
	start with a part that has no model. Their meshes must first be imported in Studio, which
	uploads them to the owner's account. Then move each entry below into VehicleConfig,
	HandlingConfig and PartConfig. The steps are in "The cyber cars" in
	docs/VEHICLE_ARCHITECTURE.md.

	tests/VehicleTests/CyberCars.spec checks these entries against ConfigValidator now, merged
	into the real catalogue, so moving them later cannot break the configuration.
]]

local Types = require("../../src/shared/Types")

local vehicles: { [string]: Types.VehicleDefinition } = {
	hypercar_01 = {
		id = "hypercar_01",
		displayName = "Hyperion Zero",
		description = "A low mid-engine hypercar with cyan LED fangs and a twin-element wing.",
		category = "Supercar",
		baseModelName = "hypercar_01",
		defaultPaint = { colorHex = "#B9BEC4", finish = "Metallic" },
		defaultSuspension = "Stock",
		slots = { "FrontBumper", "Spoiler", "Wheels" },
		stockParts = {
			Wheels = "wheels_hyperion_stock",
			FrontBumper = "front_hyperion_stock",
			Spoiler = "spoiler_hyperion_stock",
		},
		suspensionPresets = { "Stock", "Lowered" },
		fitmentTags = { "hypercar_01", "road_wheels" },
		dimensions = {
			length = 16.8,
			width = 7.3,
			height = 4.2,
			wheelbase = 9.9,
			wheelDiameter = 2.5,
		},
		unlock = { kind = "Purchase", price = 9000, minLevel = 8 },
	},

	muscle_coupe_01 = {
		id = "muscle_coupe_01",
		displayName = "Valkyrie GT",
		description = "A widebody cyber-muscle coupe with an exposed intercooler and side exhausts.",
		category = "Muscle",
		baseModelName = "muscle_coupe_01",
		defaultPaint = { colorHex = "#A9AEB3", finish = "Metallic" },
		defaultSuspension = "Stock",
		slots = { "FrontBumper", "Spoiler", "Wheels" },
		stockParts = {
			Wheels = "wheels_valkyrie_stock",
			FrontBumper = "front_valkyrie_stock",
			Spoiler = "spoiler_valkyrie_stock",
		},
		suspensionPresets = { "Stock", "Lowered", "Slammed" },
		fitmentTags = { "muscle_coupe_01", "coupe", "road_wheels" },
		dimensions = {
			length = 17.2,
			width = 7.4,
			height = 4.5,
			wheelbase = 10.2,
			wheelDiameter = 2.5,
		},
		unlock = { kind = "Purchase", price = 6500, minLevel = 5 },
	},
}

local parts: { [string]: Types.PartDefinition } = {
	wheels_hyperion_stock = {
		id = "wheels_hyperion_stock",
		displayName = "Aero Disc Seven",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	front_hyperion_stock = {
		id = "front_hyperion_stock",
		displayName = "Factory",
		slot = "FrontBumper",
		fits = { "hypercar_01" },
	},
	spoiler_hyperion_stock = {
		id = "spoiler_hyperion_stock",
		displayName = "Twin Element",
		slot = "Spoiler",
		fits = { "hypercar_01" },
	},
	wheels_valkyrie_stock = {
		id = "wheels_valkyrie_stock",
		displayName = "Turbine Five",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	front_valkyrie_stock = {
		id = "front_valkyrie_stock",
		displayName = "Factory",
		slot = "FrontBumper",
		fits = { "muscle_coupe_01" },
	},
	spoiler_valkyrie_stock = {
		id = "spoiler_valkyrie_stock",
		displayName = "GT Wing",
		slot = "Spoiler",
		fits = { "muscle_coupe_01" },
	},
}

local handling: { [string]: Types.HandlingDefinition } = {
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

return {
	vehicles = vehicles,
	parts = parts,
	handling = handling,
}
