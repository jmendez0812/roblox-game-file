local ConfigValidator = require("../../src/shared/Config/ConfigValidator")
local DrivingConfig = require("../../src/shared/Config/DrivingConfig")
local GameConfig = require("../../src/shared/Config/GameConfig")
local HandlingConfig = require("../../src/shared/Config/HandlingConfig")
local PartConfig = require("../../src/shared/Config/PartConfig")
local PlaytestConfig = require("../../src/shared/Config/PlaytestConfig")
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
	suspensions: any,
	handlings: any,
	driving: any,
	playtest: any
) -> ()

-- Validates copies of the real configuration after `mutate` has damaged them.
local function problemsAfter(mutate: Mutate): { string }
	local game = TestKit.deepCopy(GameConfig)
	local vehicles = TestKit.deepCopy(VehicleConfig)
	local themes = TestKit.deepCopy(ThemeConfig)
	local parts = TestKit.deepCopy(PartConfig)
	local slots = TestKit.deepCopy(SlotConfig)
	local suspensions = TestKit.deepCopy(SuspensionConfig)
	local handlings = TestKit.deepCopy(HandlingConfig)
	local driving = TestKit.deepCopy(DrivingConfig)
	driving.enabled = true
	local playtest = TestKit.deepCopy(PlaytestConfig)
	mutate(game, vehicles, themes, parts, slots, suspensions, handlings, driving, playtest)
	return ConfigValidator.validate(
		game,
		vehicles,
		themes,
		parts,
		slots,
		suspensions,
		handlings,
		driving,
		playtest
	)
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
				SuspensionConfig,
				HandlingConfig,
				DrivingConfig,
				PlaytestConfig
			)
			TestKit.equal(table.concat(problems, "; "), "")
		end,
	},
	{
		name = "matchmaking: shipped queue sizes are 6 minimum, 10 target, 12 maximum",
		run = function()
			TestKit.equal(GameConfig.matchmaking.minPlayers, 6, "minimum")
			TestKit.equal(GameConfig.matchmaking.targetPlayers, 10, "target")
			TestKit.equal(GameConfig.matchmaking.maxPlayers, 12, "maximum")
		end,
	},
	{
		name = "reports a broken matchmaking, progression or lobby setup",
		run = function()
			local problems = problemsAfter(function(game)
				game.matchmaking.minPlayers = 1
				game.matchmaking.targetPlayers = 14
				game.matchmaking.fillSeconds = 0
				game.progression.experiencePerLevel = 0.5
				game.lobby.featuredVehicleId = "no_such_car"
			end)
			TestKit.hasMessage(problems, "matchmaking.minPlayers must be at least")
			TestKit.hasMessage(problems, "minPlayers <= targetPlayers <= maxPlayers")
			TestKit.hasMessage(problems, "matchmaking.fillSeconds")
			TestKit.hasMessage(problems, "progression.experiencePerLevel")
			TestKit.hasMessage(problems, "no_such_car")
		end,
	},
	{
		name = "reports a queue larger than a match",
		run = function()
			local problems = problemsAfter(function(game)
				game.matchmaking.maxPlayers = 13
				game.matchmaking.targetReachedSeconds = 60
			end)
			TestKit.hasMessage(problems, "matchmaking.maxPlayers must not exceed")
			TestKit.hasMessage(problems, "targetReachedSeconds")
		end,
	},
	{
		name = "reports unsafe driving movement limits",
		run = function()
			local problems = problemsAfter(function(_, _, _, _, _, _, _, driving)
				driving.movementSpeedFactor = 2
				driving.climbAssist = 1.5
				driving.climbAssistSpeed = 0
				driving.maxVerticalSpeed = 0 / 0
			end)
			TestKit.hasMessage(problems, "driving.movementSpeedFactor")
			TestKit.hasMessage(problems, "driving.maxVerticalSpeed")
			TestKit.hasMessage(problems, "driving.climbAssist")
			TestKit.hasMessage(problems, "driving.climbAssistSpeed")
		end,
	},
	{
		name = "reports an unsafe exit step limit",
		run = function()
			local problems = problemsAfter(function(_, _, _, _, _, _, _, driving)
				driving.maxExitStepUp = math.huge
				driving.resetHoldMaxSeconds = 0
			end)
			TestKit.hasMessage(problems, "driving.maxExitStepUp")
			TestKit.hasMessage(problems, "driving.resetHoldMaxSeconds")
		end,
	},
	{
		name = "MVP content: five original vehicles plus imports, five themes, twelve players",
		run = function()
			local vehicleCount, themeCount = 0, 0
			for _ in VehicleConfig do
				vehicleCount += 1
			end
			for _ in ThemeConfig do
				themeCount += 1
			end
			local imports = 0
			for id in require("../../src/shared/Config/ImportedCars") do
				assert(VehicleConfig[id], "Missing registered vehicle " .. id)
				imports += 1
			end
			TestKit.equal(vehicleCount, 5 + imports, "vehicles")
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
		name = "reports handling that would break the physics",
		run = function()
			local function expect(fragment: string, mutate: (car: any, handlings: any) -> ())
				TestKit.hasMessage(
					problemsAfter(function(_, _, _, _, _, _, handlings)
						mutate(handlings.tuner_coupe_01, handlings)
					end),
					fragment
				)
			end
			expect("suspension.stiffness must be from", function(car)
				car.suspension.stiffness = 30
			end)
			expect("tires.rearGrip must be from", function(car)
				car.tires.rearGrip = nil
			end)
			expect("brakes.force must be from", function(car)
				car.brakes = nil
			end)
			expect("mass must be from", function(car)
				car.mass = 0 / 0
			end)
			expect("must be positive and get smaller", function(car)
				car.engine.gearRatios = { 2, 3 }
			end)
			expect("rpm must rise", function(car)
				car.engine.peakRpm = 9000
			end)
			expect("no vehicle has this id", function(car, handlings)
				handlings.spaceship = car
			end)
			expect("needs an entry in HandlingConfig", function(_, handlings)
				handlings.tuner_coupe_01 = nil
			end)
		end,
	},
	{
		name = "stationary cars do not require handling",
		run = function()
			local errors = problemsAfter(function(_, _, _, _, _, _, handlings, driving)
				driving.enabled = false
				handlings.tuner_coupe_01 = nil
			end)
			TestKit.equal(#errors, 0)
		end,
	},
	{
		name = "a vehicle only needs handling while players can use it",
		run = function()
			local function without(unlockAll: any): { string }
				return problemsAfter(function(_, _, _, _, _, _, handlings, _, playtest)
					-- Only the sports coupe lacks handling in this synthetic driving fixture.
					for id in require("../../src/shared/Config/ImportedCars") do
						handlings[id] = TestKit.deepCopy(handlings.tuner_coupe_01)
					end
					handlings.sports_coupe_01 = nil
					playtest.unlockAllVehicles = unlockAll
				end)
			end
			TestKit.hasMessage(without(true), "needs an entry in HandlingConfig")
			TestKit.equal(table.concat(without(false), "; "), "")
			TestKit.hasMessage(without("yes"), "unlockAllVehicles must be true or false")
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
					for _, car in vehicles do
						if car.unlock.kind == "Starter" then
							car.unlock = { kind = "Purchase", price = 1, minLevel = 1 }
						end
					end
				end),
				"at least one vehicle must be a Starter"
			)
		end,
	},
}
