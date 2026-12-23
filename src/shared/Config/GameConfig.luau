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
		themeReveal = 5,
		studioBuild = 90,
		lock = 2,
		votePerVehicle = 25,
		vehicleSelection = 25,
		showcasePerVehicle = 5,
		votingPerGroup = 40,
		results = 12,
		cleanup = 5,
	},

	-- Finding players for a Showdown. Quick Play and the arena terminal share one queue.
	matchmaking = {
		-- A match never starts with fewer queued players than this.
		minPlayers = 6,
		-- Once this many are queued, the match starts soon instead of waiting for more.
		targetPlayers = 10,
		maxPlayers = 12,
		-- Once the minimum is queued, how long to wait for more players before starting anyway.
		fillSeconds = 30,
		-- Once the target is queued, how long before the match starts.
		targetReachedSeconds = 8,
		-- How long matched players see "match found" before the hand-off finishes.
		matchFoundSeconds = 6,
		-- How close to the arena terminal a player must stand to queue from it, in studs.
		terminalReach = 18,
	},

	-- Player level from experience. Nothing awards experience until matches exist (Phase 3).
	progression = {
		experiencePerLevel = 500,
	},

	lobby = {
		-- The car on the showroom's display platform. Any vehicle id from VehicleConfig.
		featuredVehicleId = "tuner_coupe_01",
		-- How fast the display platform turns, in degrees per second.
		turntableDegreesPerSecond = 6,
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
