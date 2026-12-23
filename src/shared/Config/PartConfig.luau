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

	bed_boulder_cage = {
		id = "bed_boulder_cage",
		displayName = "Bed Cage",
		slot = "Accessories",
		fits = { "offroad_pickup_01" },
	},
	bed_boulder_expedition = {
		id = "bed_boulder_expedition",
		displayName = "Expedition",
		slot = "Accessories",
		fits = { "offroad_pickup_01" },
	},
	bed_boulder_sport = {
		id = "bed_boulder_sport",
		displayName = "Sport Bar",
		slot = "Accessories",
		fits = { "offroad_pickup_01" },
	},
	bed_boulder_stock = {
		id = "bed_boulder_stock",
		displayName = "Factory Bed",
		slot = "Accessories",
		fits = { "offroad_pickup_01" },
	},
	exhaust_boulder_dual = {
		id = "exhaust_boulder_dual",
		displayName = "Dual",
		slot = "Exhaust",
		fits = { "offroad_pickup_01" },
	},
	exhaust_boulder_stacks = {
		id = "exhaust_boulder_stacks",
		displayName = "Stacks",
		slot = "Exhaust",
		fits = { "offroad_pickup_01" },
	},
	exhaust_boulder_stock = {
		id = "exhaust_boulder_stock",
		displayName = "Factory",
		slot = "Exhaust",
		fits = { "offroad_pickup_01" },
	},
	exhaust_solvane_box = {
		id = "exhaust_solvane_box",
		displayName = "Center Box",
		slot = "Exhaust",
		fits = { "sports_coupe_01" },
	},
	exhaust_solvane_oval = {
		id = "exhaust_solvane_oval",
		displayName = "Twin Oval",
		slot = "Exhaust",
		fits = { "sports_coupe_01" },
	},
	exhaust_solvane_quad = {
		id = "exhaust_solvane_quad",
		displayName = "Factory Quad",
		slot = "Exhaust",
		fits = { "sports_coupe_01" },
	},
	exhaust_solvane_titan = {
		id = "exhaust_solvane_titan",
		displayName = "Titanium Quad",
		slot = "Exhaust",
		fits = { "sports_coupe_01" },
	},
	front_boulder_prerunner = {
		id = "front_boulder_prerunner",
		displayName = "Prerunner",
		slot = "FrontBumper",
		fits = { "offroad_pickup_01" },
	},
	front_boulder_stock = {
		id = "front_boulder_stock",
		displayName = "Factory",
		slot = "FrontBumper",
		fits = { "offroad_pickup_01" },
	},
	front_boulder_winch = {
		id = "front_boulder_winch",
		displayName = "Winch",
		slot = "FrontBumper",
		fits = { "offroad_pickup_01" },
	},
	front_solvane_heritage = {
		id = "front_solvane_heritage",
		displayName = "Heritage",
		slot = "FrontBumper",
		fits = { "sports_coupe_01" },
	},
	front_solvane_sport = {
		id = "front_solvane_sport",
		displayName = "Sport",
		slot = "FrontBumper",
		fits = { "sports_coupe_01" },
	},
	front_solvane_stock = {
		id = "front_solvane_stock",
		displayName = "Factory",
		slot = "FrontBumper",
		fits = { "sports_coupe_01" },
	},
	front_solvane_track = {
		id = "front_solvane_track",
		displayName = "Track",
		slot = "FrontBumper",
		fits = { "sports_coupe_01" },
	},
	hood_boulder_extractor = {
		id = "hood_boulder_extractor",
		displayName = "Extractor",
		slot = "Hood",
		fits = { "offroad_pickup_01" },
	},
	hood_boulder_scoop = {
		id = "hood_boulder_scoop",
		displayName = "Scoop",
		slot = "Hood",
		fits = { "offroad_pickup_01" },
	},
	hood_boulder_stock = {
		id = "hood_boulder_stock",
		displayName = "Factory",
		slot = "Hood",
		fits = { "offroad_pickup_01" },
	},
	hood_solvane_carbon = {
		id = "hood_solvane_carbon",
		displayName = "Carbon",
		slot = "Hood",
		fits = { "sports_coupe_01" },
	},
	hood_solvane_dome = {
		id = "hood_solvane_dome",
		displayName = "Power Dome",
		slot = "Hood",
		fits = { "sports_coupe_01" },
	},
	hood_solvane_stock = {
		id = "hood_solvane_stock",
		displayName = "Factory",
		slot = "Hood",
		fits = { "sports_coupe_01" },
	},
	hood_solvane_vented = {
		id = "hood_solvane_vented",
		displayName = "Vented",
		slot = "Hood",
		fits = { "sports_coupe_01" },
	},
	rear_boulder_steel = {
		id = "rear_boulder_steel",
		displayName = "Steel",
		slot = "RearBumper",
		fits = { "offroad_pickup_01" },
	},
	rear_boulder_stock = {
		id = "rear_boulder_stock",
		displayName = "Factory",
		slot = "RearBumper",
		fits = { "offroad_pickup_01" },
	},
	rear_boulder_tube = {
		id = "rear_boulder_tube",
		displayName = "Tube",
		slot = "RearBumper",
		fits = { "offroad_pickup_01" },
	},
	rear_solvane_sport = {
		id = "rear_solvane_sport",
		displayName = "Sport",
		slot = "RearBumper",
		fits = { "sports_coupe_01" },
	},
	rear_solvane_stock = {
		id = "rear_solvane_stock",
		displayName = "Factory",
		slot = "RearBumper",
		fits = { "sports_coupe_01" },
	},
	rear_solvane_track = {
		id = "rear_solvane_track",
		displayName = "Track",
		slot = "RearBumper",
		fits = { "sports_coupe_01" },
	},
	skirts_boulder_rock = {
		id = "skirts_boulder_rock",
		displayName = "Rock Sliders",
		slot = "SideSkirts",
		fits = { "offroad_pickup_01" },
	},
	skirts_boulder_stock = {
		id = "skirts_boulder_stock",
		displayName = "Factory",
		slot = "SideSkirts",
		fits = { "offroad_pickup_01" },
	},
	skirts_boulder_street = {
		id = "skirts_boulder_street",
		displayName = "Street",
		slot = "SideSkirts",
		fits = { "offroad_pickup_01" },
	},
	skirts_solvane_sport = {
		id = "skirts_solvane_sport",
		displayName = "Sport",
		slot = "SideSkirts",
		fits = { "sports_coupe_01" },
	},
	skirts_solvane_stock = {
		id = "skirts_solvane_stock",
		displayName = "Factory",
		slot = "SideSkirts",
		fits = { "sports_coupe_01" },
	},
	skirts_solvane_track = {
		id = "skirts_solvane_track",
		displayName = "Track",
		slot = "SideSkirts",
		fits = { "sports_coupe_01" },
	},
	skirts_solvane_wide = {
		id = "skirts_solvane_wide",
		displayName = "Wide",
		slot = "SideSkirts",
		fits = { "sports_coupe_01" },
	},
	spoiler_solvane_arc = {
		id = "spoiler_solvane_arc",
		displayName = "Arc",
		slot = "Spoiler",
		fits = { "sports_coupe_01" },
	},
	spoiler_solvane_stock = {
		id = "spoiler_solvane_stock",
		displayName = "Factory",
		slot = "Spoiler",
		fits = { "sports_coupe_01" },
	},
	spoiler_solvane_twin = {
		id = "spoiler_solvane_twin",
		displayName = "Twin Deck",
		slot = "Spoiler",
		fits = { "sports_coupe_01" },
	},
	wheels_beadlock_eight = {
		id = "wheels_beadlock_eight",
		displayName = "Beadlock Eight",
		slot = "Wheels",
		fits = { "offroad_wheels" },
	},
	wheels_boulder_stock = {
		id = "wheels_boulder_stock",
		displayName = "Factory Boulder",
		slot = "Wheels",
		fits = { "offroad_pickup_01" },
	},
	wheels_canyon_five = {
		id = "wheels_canyon_five",
		displayName = "Canyon Five",
		slot = "Wheels",
		fits = { "offroad_wheels" },
	},
	wheels_deep_dish = {
		id = "wheels_deep_dish",
		displayName = "Deep Dish",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	wheels_mesh_fourteen = {
		id = "wheels_mesh_fourteen",
		displayName = "Mesh Fourteen",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	wheels_monoblock = {
		id = "wheels_monoblock",
		displayName = "Monoblock",
		slot = "Wheels",
		fits = { "road_wheels" },
	},
	wheels_rally_steel = {
		id = "wheels_rally_steel",
		displayName = "Rally Steel",
		slot = "Wheels",
		fits = { "offroad_wheels" },
	},
	wheels_solvane_stock = {
		id = "wheels_solvane_stock",
		displayName = "Factory Solvane",
		slot = "Wheels",
		fits = { "sports_coupe_01" },
	},
	wheels_split_seven = {
		id = "wheels_split_seven",
		displayName = "Split Seven",
		slot = "Wheels",
		fits = { "road_wheels" },
	},

	-- Factory parts of the cyber cars.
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

if require("./ImportedCars").kestrel_r then
	parts.wheels_kestrel_stock = {
		id = "wheels_kestrel_stock",
		displayName = "Feather Six",
		slot = "Wheels",
		fits = { "kestrel_r" },
	}
	parts.exhaust_kestrel_stock = {
		id = "exhaust_kestrel_stock",
		displayName = "Twin oval",
		slot = "Exhaust",
		fits = { "kestrel_r" },
	}
	parts.exhaust_kestrel_quad = {
		id = "exhaust_kestrel_quad",
		displayName = "Quad titanium",
		slot = "Exhaust",
		fits = { "kestrel_r" },
	}
	parts.spoiler_kestrel_stock = {
		id = "spoiler_kestrel_stock",
		displayName = "Ducktail",
		slot = "Spoiler",
		fits = { "kestrel_r" },
	}
	parts.spoiler_kestrel_track = {
		id = "spoiler_kestrel_track",
		displayName = "Carbon bridge",
		slot = "Spoiler",
		fits = { "kestrel_r" },
	}
end

return parts
