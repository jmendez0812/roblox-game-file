--[[
	Vehicle catalogue.

	`id` is written into player save data, so it must never change once released.
	Rename a vehicle through `displayName` instead.

	Vehicles do not list compatible parts. Each part names the slot and fitment tags it
	needs, so adding a part never requires editing every vehicle.

	`stockParts` names the factory part for each slot players can customize. A slot without one
	is not offered yet, because that area is still modelled as part of the body.

	How a vehicle drives is in HandlingConfig. Prices and levels are provisional until playtested.
]]

local Types = require("../Types")

local vehicles: { [string]: Types.VehicleDefinition } = {
	tuner_coupe_01 = {
		id = "tuner_coupe_01",
		displayName = "Hoshi RS",
		description = "A light, compact coupe with huge tuning potential.",
		category = "Tuner",
		baseModelName = "tuner_coupe_01",
		defaultPaint = { colorHex = "#D8DCE0", finish = "Gloss" },
		defaultSuspension = "Stock",
		slots = {
			"FrontBumper",
			"RearBumper",
			"SideSkirts",
			"Spoiler",
			"Hood",
			"Wheels",
			"Exhaust",
		},
		stockParts = {
			Wheels = "wheels_hoshi_stock",
			FrontBumper = "front_hoshi_stock",
			RearBumper = "rear_hoshi_stock",
			SideSkirts = "skirts_hoshi_stock",
			Hood = "hood_hoshi_stock",
			Spoiler = "spoiler_hoshi_stock",
		},
		suspensionPresets = { "Stock", "Lowered", "Slammed" },
		fitmentTags = { "tuner_coupe_01", "coupe", "road_wheels" },
		dimensions = {
			length = 15,
			width = 6.2,
			height = 4.5,
			wheelbase = 9,
			wheelDiameter = 2.2,
		},
		unlock = { kind = "Starter" },
	},

	sports_coupe_01 = {
		id = "sports_coupe_01",
		displayName = "Solvane GT",
		description = "A wide, modern sports coupe with a long hood and clean lines.",
		category = "Sports",
		baseModelName = "sports_coupe_01",
		defaultPaint = { colorHex = "#1B4FD6", finish = "Metallic" },
		defaultSuspension = "Stock",
		slots = {
			"FrontBumper",
			"RearBumper",
			"SideSkirts",
			"Spoiler",
			"Hood",
			"Wheels",
			"Exhaust",
		},
		stockParts = {
			Wheels = "wheels_solvane_stock",
			FrontBumper = "front_solvane_stock",
			RearBumper = "rear_solvane_stock",
			SideSkirts = "skirts_solvane_stock",
			Hood = "hood_solvane_stock",
			Spoiler = "spoiler_solvane_stock",
			Exhaust = "exhaust_solvane_quad",
		},
		suspensionPresets = { "Stock", "Lowered", "Slammed" },
		fitmentTags = { "sports_coupe_01", "coupe", "road_wheels" },
		dimensions = {
			length = 16,
			width = 6.8,
			height = 4.3,
			wheelbase = 9.6,
			wheelDiameter = 2.4,
		},
		unlock = { kind = "Purchase", price = 4000, minLevel = 3 },
	},

	offroad_pickup_01 = {
		id = "offroad_pickup_01",
		displayName = "Boulderjack 4x4",
		description = "A tall, rugged pickup built for dirt, rocks and big tires.",
		category = "OffRoad",
		baseModelName = "offroad_pickup_01",
		defaultPaint = { colorHex = "#B5562B", finish = "Gloss" },
		defaultSuspension = "Stock",
		slots = {
			"FrontBumper",
			"RearBumper",
			"SideSkirts",
			"Hood",
			"Wheels",
			"Exhaust",
			"Accessories",
		},
		stockParts = {
			Wheels = "wheels_boulder_stock",
			FrontBumper = "front_boulder_stock",
			RearBumper = "rear_boulder_stock",
			SideSkirts = "skirts_boulder_stock",
			Hood = "hood_boulder_stock",
			Exhaust = "exhaust_boulder_stock",
			Accessories = "bed_boulder_stock",
		},
		suspensionPresets = { "Stock", "Lowered", "Lifted" },
		fitmentTags = { "offroad_pickup_01", "truck", "offroad_wheels" },
		dimensions = {
			length = 18.5,
			width = 7.2,
			height = 6.6,
			wheelbase = 11.2,
			wheelDiameter = 3.1,
		},
		unlock = { kind = "Purchase", price = 3000, minLevel = 2 },
	},

	-- The cyber cars, modelled in art/cars and built by art/build_cars.py.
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

for id, car in require("./ImportedCars") do
	assert(not vehicles[id], "Duplicate imported car " .. id)
	vehicles[id] = {
		id = id,
		baseModelName = id,
		displayName = car.name,
		description = "Custom road build with interchangeable wheels.",
		category = "Tuner",
		defaultPaint = { colorHex = "#D8DCE0", finish = "Gloss" },
		defaultSuspension = "Stock",
		slots = { "Wheels" },
		stockParts = { Wheels = "wheels_apex_five" },
		suspensionPresets = { "Stock", "Lowered", "Slammed" },
		fitmentTags = { id, "road_wheels" },
		dimensions = {
			length = car.length,
			width = car.width,
			height = car.height,
			wheelDiameter = car.diameter,
			wheelbase = car.rear - car.front,
		},
		unlock = { kind = "Starter" },
	}
end

-- Enabled atomically with the body and five kit models by import_car install.
local kestrel = vehicles.kestrel_r
if kestrel then
	kestrel.description =
		"Wide-track grand tourer with forged split-six wheels and an integrated ducktail."
	kestrel.defaultPaint = { colorHex = "#0D787B", finish = "Metallic" }
	kestrel.slots = { "Wheels", "Spoiler", "Exhaust" }
	kestrel.stockParts = {
		Wheels = "wheels_kestrel_stock",
		Exhaust = "exhaust_kestrel_stock",
		Spoiler = "spoiler_kestrel_stock",
	}
end

return vehicles
