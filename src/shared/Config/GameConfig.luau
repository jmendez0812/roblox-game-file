--[[
	Match structure and scoring rules. Durations are in seconds.

	Customization length is set per theme in ThemeConfig, not here.
]]

local GameConfig = {
	match = {
		minPlayers = 2,
		maxPlayers = 12,
		showcaseGroupSize = 6,
	},

	phaseSeconds = {
		intermission = 20,
		themeReveal = 8,
		vehicleSelection = 20,
		showcasePerVehicle = 12,
		votingPerGroup = 40,
		results = 15,
		cleanup = 5,
	},

	voting = {
		minRating = 1,
		maxRating = 5,
		weights = {
			style = 0.40,
			theme = 0.35,
			creativity = 0.25,
		},
	},
}

return GameConfig
