--[[
	Competition themes. Adding an entry here is all a new theme needs.

	An empty `eligibleCategories` or `allowedFinishes` list means no restriction.

	`budget` is temporary competition currency, unrelated to a player's Show Coins.
	Budgets are provisional until parts have prices.
]]

local Types = require("../Types")

local themes: { [string]: Types.ThemeDefinition } = {
	midnight_street = {
		id = "midnight_street",
		displayName = "Midnight Street Racing",
		description = "Build the car everyone remembers from a late-night run.",
		eligibleCategories = {},
		allowedFinishes = {},
		budget = 10000,
		customizationSeconds = 300,
		environmentId = "midnight_street",
		rewardMultiplier = 1,
	},

	clean_build = {
		id = "clean_build",
		displayName = "Clean Build",
		description = "Less is more. Tasteful, balanced and nothing out of place.",
		eligibleCategories = {},
		allowedFinishes = {},
		budget = 6000,
		customizationSeconds = 300,
		environmentId = "studio_white",
		rewardMultiplier = 1,
	},

	drift_king = {
		id = "drift_king",
		displayName = "Drift King",
		description = "Low, wide and loud. Make it look fast while going sideways.",
		eligibleCategories = { "Tuner", "Sports", "Muscle" },
		allowedFinishes = {},
		budget = 10000,
		customizationSeconds = 300,
		environmentId = "drift_circuit",
		rewardMultiplier = 1,
	},

	offroad_king = {
		id = "offroad_king",
		displayName = "Off-Road King",
		description = "Mud, rocks and no road in sight. Build something unstoppable.",
		eligibleCategories = { "OffRoad", "Truck", "SUV", "Rally" },
		allowedFinishes = {},
		budget = 10000,
		customizationSeconds = 300,
		environmentId = "desert_trail",
		rewardMultiplier = 1,
	},

	all_black = {
		id = "all_black",
		displayName = "All Black Everything",
		description = "One color, endless attitude. Win with shape and finish.",
		eligibleCategories = {},
		budget = 8000,
		customizationSeconds = 300,
		allowedFinishes = { "Gloss", "Metallic", "Matte" },
		environmentId = "dark_warehouse",
		rewardMultiplier = 1,
	},
}

return themes
