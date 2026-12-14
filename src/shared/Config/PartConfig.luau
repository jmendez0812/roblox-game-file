--[[
	Catalogue of parts that can be fitted to vehicles.

	`id` is written into player save data, so it must never change once released. Each part
	has a model of the same name in assets/Parts.

	A part fits a vehicle that has its slot and at least one of the tags in `fits`.
	Factory parts are listed here too: see `stockParts` in VehicleConfig.
]]

local Types = require("../Types")

local parts: { [string]: Types.PartDefinition } = {
	wheels_hoshi_stock = {
		id = "wheels_hoshi_stock",
		displayName = "Factory Six",
		slot = "Wheels",
		fits = { "tuner_coupe_01" },
	},
	wheels_apex_five = {
		id = "wheels_apex_five",
		displayName = "Apex Five",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	wheels_bronze_eight = {
		id = "wheels_bronze_eight",
		displayName = "Bronze Eight",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	wheels_aero_disc = {
		id = "wheels_aero_disc",
		displayName = "Aero Disc",
		slot = "Wheels",
		fits = { "road_wheels" },
	},

	spoiler_hoshi_stock = {
		id = "spoiler_hoshi_stock",
		displayName = "Factory Ducktail",
		slot = "Spoiler",
		fits = { "tuner_coupe_01" },
	},
	spoiler_street_wing = {
		id = "spoiler_street_wing",
		displayName = "Street Wing",
		slot = "Spoiler",
		fits = { "coupe" },
	},
	spoiler_gt_wing = {
		id = "spoiler_gt_wing",
		displayName = "GT Wing",
		slot = "Spoiler",
		fits = { "coupe" },
	},

	front_hoshi_stock = {
		id = "front_hoshi_stock",
		displayName = "Factory",
		slot = "FrontBumper",
		fits = { "tuner_coupe_01" },
	},
	front_hoshi_street = {
		id = "front_hoshi_street",
		displayName = "Street",
		slot = "FrontBumper",
		fits = { "tuner_coupe_01" },
	},
	front_hoshi_track = {
		id = "front_hoshi_track",
		displayName = "Track",
		slot = "FrontBumper",
		fits = { "tuner_coupe_01" },
	},

	rear_hoshi_stock = {
		id = "rear_hoshi_stock",
		displayName = "Factory",
		slot = "RearBumper",
		fits = { "tuner_coupe_01" },
	},
	rear_hoshi_street = {
		id = "rear_hoshi_street",
		displayName = "Street",
		slot = "RearBumper",
		fits = { "tuner_coupe_01" },
	},
	rear_hoshi_track = {
		id = "rear_hoshi_track",
		displayName = "Track",
		slot = "RearBumper",
		fits = { "tuner_coupe_01" },
	},

	skirts_hoshi_stock = {
		id = "skirts_hoshi_stock",
		displayName = "Factory",
		slot = "SideSkirts",
		fits = { "tuner_coupe_01" },
	},
	skirts_hoshi_street = {
		id = "skirts_hoshi_street",
		displayName = "Street",
		slot = "SideSkirts",
		fits = { "tuner_coupe_01" },
	},
	skirts_hoshi_track = {
		id = "skirts_hoshi_track",
		displayName = "Track",
		slot = "SideSkirts",
		fits = { "tuner_coupe_01" },
	},

	hood_hoshi_stock = {
		id = "hood_hoshi_stock",
		displayName = "Factory",
		slot = "Hood",
		fits = { "tuner_coupe_01" },
	},
	hood_hoshi_vented = {
		id = "hood_hoshi_vented",
		displayName = "Vented",
		slot = "Hood",
		fits = { "tuner_coupe_01" },
	},
	hood_hoshi_scoop = {
		id = "hood_hoshi_scoop",
		displayName = "Scoop",
		slot = "Hood",
		fits = { "tuner_coupe_01" },
	},
}

return parts
