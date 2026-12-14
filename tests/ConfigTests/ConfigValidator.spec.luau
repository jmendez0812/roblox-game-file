local ConfigValidator = require("../../src/shared/Config/ConfigValidator")
local GameConfig = require("../../src/shared/Config/GameConfig")
local PartConfig = require("../../src/shared/Config/PartConfig")
local SlotConfig = require("../../src/shared/Config/SlotConfig")
local SuspensionConfig = require("../../src/shared/Config/SuspensionConfig")
local ThemeConfig = require("../../src/shared/Config/ThemeConfig")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")
local TestKit = require("../TestKit")

type Mutate = (
	game: any,
	vehicles: any,
	themes: any,
	parts: any,
	slots: any,
	suspensions: any
) -> ()

-- Validates copies of the real configuration after `mutate` has damaged them.
local function problemsAfter(mutate: Mutate): { string }
	local game = TestKit.deepCopy(GameConfig)
	local vehicles = TestKit.deepCopy(VehicleConfig)
	local themes = TestKit.deepCopy(ThemeConfig)
	local parts = TestKit.deepCopy(PartConfig)
	local slots = TestKit.deepCopy(SlotConfig)
	local suspensions = TestKit.deepCopy(SuspensionConfig)
	mutate(game, vehicles, themes, parts, slots, suspensions)
	return ConfigValidator.validate(game, vehicles, themes, parts, slots, suspensions)
end

return {
	{
		name = "shipped configuration is valid",
		run = function()
			local problems = ConfigValidator.validate(
				GameConfig,
				VehicleConfig,
				ThemeConfig,
				PartConfig,
				SlotConfig,
				SuspensionConfig
			)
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
		name = "reports broken parts and factory parts",
		run = function()
			local function expect(fragment: string, mutate: (vehicles: any, parts: any) -> ())
				TestKit.hasMessage(
					problemsAfter(function(_, vehicles, _, parts)
						mutate(vehicles, parts)
					end),
					fragment
				)
			end
			expect("fits no vehicle", function(_, parts)
				parts.wheels_apex_five.fits = { "boat" }
			end)
			expect("displayName is missing", function(_, parts)
				parts.wheels_apex_five.displayName = nil
			end)
			expect("does not match its key", function(_, parts)
				parts.wheels_apex_five.id = "other"
			end)
			expect("does not exist", function(vehicles)
				vehicles.tuner_coupe_01.stockParts.Wheels = "missing"
			end)
			expect("does not fit Wheels", function(vehicles)
				vehicles.tuner_coupe_01.stockParts.Wheels = "spoiler_gt_wing"
			end)
			expect("not in slots", function(vehicles)
				vehicles.tuner_coupe_01.stockParts.Accessories = "wheels_apex_five"
			end)
		end,
	},
	{
		name = "reports slots that would have no tab, or a confusing one",
		run = function()
			local function expect(fragment: string, mutate: (slots: any) -> ())
				TestKit.hasMessage(
					problemsAfter(function(_, _, _, _, slots)
						mutate(slots)
					end),
					fragment
				)
			end
			expect("slot Wheels: has no entry", function(slots)
				table.remove(slots, 1)
			end)
			expect("slot Wheels: label is missing", function(slots)
				slots[1].label = nil
			end)
			expect("slot FrontBumper: listed twice", function(slots)
				table.insert(slots, { slot = "FrontBumper", label = "Nose" })
			end)
			expect("is already used", function(slots)
				slots[2].label = slots[1].label
			end)
		end,
	},
	{
		name = "reports suspension presets that would break a car or the panel",
		run = function()
			local function expect(fragment: string, mutate: (presets: any, vehicles: any) -> ())
				TestKit.hasMessage(
					problemsAfter(function(_, vehicles, _, _, _, suspensions)
						mutate(suspensions, vehicles)
					end),
					fragment
				)
			end
			expect("suspension Slammed has no entry", function(presets)
				presets.Slammed = nil
			end)
			expect("suspension Slammed must move it less than", function(presets)
				presets.Slammed.rideHeight = -2
			end)
			expect("suspension Slammed must move it less than", function(presets)
				presets.Slammed.rideHeight = nil
			end)
			expect("suspension Lowered: camber must be", function(presets)
				presets.Lowered.camber = 0 / 0
			end)
			expect("suspension Lowered: displayName is missing", function(presets)
				presets.Lowered.displayName = nil
			end)
			expect("suspension Stock is listed twice", function(_, vehicles)
				table.insert(vehicles.tuner_coupe_01.suspensionPresets, "Stock")
			end)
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
