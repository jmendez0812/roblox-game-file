local ConfigValidator = require("../../src/shared/Config/ConfigValidator")
local GameConfig = require("../../src/shared/Config/GameConfig")
local ThemeConfig = require("../../src/shared/Config/ThemeConfig")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")
local TestKit = require("../TestKit")

-- Validates copies of the real configuration after `mutate` has damaged them.
local function problemsAfter(mutate: (game: any, vehicles: any, themes: any) -> ()): { string }
	local game = TestKit.deepCopy(GameConfig)
	local vehicles = TestKit.deepCopy(VehicleConfig)
	local themes = TestKit.deepCopy(ThemeConfig)
	mutate(game, vehicles, themes)
	return ConfigValidator.validate(game, vehicles, themes)
end

return {
	{
		name = "shipped configuration is valid",
		run = function()
			local problems = ConfigValidator.validate(GameConfig, VehicleConfig, ThemeConfig)
			TestKit.equal(table.concat(problems, "; "), "")
		end,
	},
	{
		name = "MVP content: three vehicles, five themes, twelve players",
		run = function()
			local vehicleCount, themeCount = 0, 0
			for _ in VehicleConfig do
				vehicleCount += 1
			end
			for _ in ThemeConfig do
				themeCount += 1
			end
			TestKit.equal(vehicleCount, 3, "vehicles")
			TestKit.equal(themeCount, 5, "themes")
			TestKit.equal(GameConfig.match.maxPlayers, 12, "maxPlayers")
		end,
	},
	{
		name = "rejects voting weights that do not add up to 1",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(game)
					game.voting.weights.style = 0.5
				end),
				"must add up to 1"
			)
		end,
	},
	{
		name = "rejects a one-player match, where nobody could vote",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(game)
					game.match.minPlayers = 1
				end),
				"minPlayers must be at least 2"
			)
		end,
	},
	{
		name = "rejects a theme that no vehicle can enter",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(_, _, themes)
					themes.drift_king.eligibleCategories = { "Luxury" }
				end),
				"theme drift_king: no vehicle in VehicleConfig is eligible"
			)
		end,
	},
	{
		name = "rejects fields missing from an entry",
		run = function()
			local problems = problemsAfter(function(_, vehicles, themes)
				themes.clean_build.rewardMultiplier = nil
				vehicles.tuner_coupe_01.displayName = nil
			end)
			TestKit.hasMessage(problems, "theme clean_build: rewardMultiplier must be positive")
			TestKit.hasMessage(problems, "vehicle tuner_coupe_01: displayName is missing")
		end,
	},
	{
		name = "rejects NaN and infinite numbers",
		run = function()
			local problems = problemsAfter(function(_, _, themes)
				themes.clean_build.budget = 0 / 0
				themes.all_black.customizationSeconds = math.huge
			end)
			TestKit.hasMessage(problems, "theme clean_build: budget")
			TestKit.hasMessage(problems, "theme all_black: customizationSeconds")
		end,
	},
	{
		name = "rejects an id that differs from its key",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(_, vehicles)
					vehicles.tuner_coupe_01.id = "typo"
				end),
				"does not match its key"
			)
		end,
	},
	{
		name = "rejects malformed paint colors",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(_, vehicles)
					vehicles.sports_coupe_01.defaultPaint.colorHex = "blue"
				end),
				"is not #RRGGBB"
			)
		end,
	},
	{
		name = "rejects a catalogue with no starter vehicle",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(_, vehicles)
					vehicles.tuner_coupe_01.unlock = { kind = "Purchase", price = 1, minLevel = 1 }
				end),
				"at least one vehicle must be a Starter"
			)
		end,
	},
}
