--[[
	Checks configuration for mistakes the type checker cannot see, such as a theme no
	vehicle can enter, or a field missing from a catalogue entry. Runs in the automated tests and again when a server starts.

	`validate` returns a list of readable problems; an empty list means valid.
]]

local PartRules = require("../Vehicles/PartRules")
local Types = require("../Types")

type Parts = { [string]: Types.PartDefinition }
type Vehicles = { [string]: Types.VehicleDefinition }
type Slots = { Types.SlotDefinition }
type Suspensions = { [string]: Types.SuspensionDefinition }
type Themes = { [string]: Types.ThemeDefinition }

type GameRules = {
	match: { minPlayers: number, maxPlayers: number, showcaseGroupSize: number },
	phaseSeconds: { [string]: number },
	voting: { minRating: number, maxRating: number, weights: { [string]: number } },
}

local WEIGHT_TOLERANCE = 1e-6
local MAX_CAMBER = 15

local ConfigValidator = {}

-- These take `unknown` because Luau does not report fields missing from catalogue entries.
local function isText(value: unknown): boolean
	return type(value) == "string" and value ~= ""
end

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value > 0 and value < math.huge
end

local function isWholePositive(value: unknown): boolean
	return type(value) == "number" and isPositive(value) and value % 1 == 0
end

local function validateGame(game: GameRules, report: (string) -> ())
	local match = game.match
	for name, value in match :: { [string]: number } do
		if not isWholePositive(value) then
			report(`match.{name} must be a positive whole number`)
		end
	end
	if match.minPlayers < 2 then
		report("match.minPlayers must be at least 2, because players cannot vote for themselves")
	end
	if match.minPlayers > match.maxPlayers then
		report("match.minPlayers must not exceed match.maxPlayers")
	end

	for name, seconds in game.phaseSeconds do
		if not isPositive(seconds) then
			report(`phaseSeconds.{name} must be positive`)
		end
	end

	if game.voting.minRating >= game.voting.maxRating then
		report("voting.minRating must be below voting.maxRating")
	end
	local totalWeight = 0
	for name, weight in game.voting.weights do
		if not isPositive(weight) then
			report(`voting.weights.{name} must be positive`)
		end
		totalWeight += weight
	end
	if math.abs(totalWeight - 1) > WEIGHT_TOLERANCE then
		report(`voting.weights must add up to 1, got {totalWeight}`)
	end
end

local function validateVehicles(vehicles: Vehicles, report: (string) -> ())
	local hasStarter = false

	for key, vehicle in vehicles do
		local function reportVehicle(problem: string)
			report(`vehicle {key}: {problem}`)
		end

		if vehicle.id ~= key then
			reportVehicle(`id "{vehicle.id}" does not match its key`)
		end
		for _, field in { "displayName", "description", "category", "baseModelName" } do
			if not isText((vehicle :: any)[field]) then
				reportVehicle(`{field} is missing or empty`)
			end
		end
		if not string.match(vehicle.defaultPaint.colorHex, "^#%x%x%x%x%x%x$") then
			reportVehicle(`defaultPaint.colorHex "{vehicle.defaultPaint.colorHex}" is not #RRGGBB`)
		end
		if not table.find(vehicle.suspensionPresets, vehicle.defaultSuspension) then
			reportVehicle("defaultSuspension is not in suspensionPresets")
		end
		if #vehicle.fitmentTags == 0 then
			reportVehicle("fitmentTags is empty, so no part could ever fit")
		end

		local seenSlots = {}
		for _, slot in vehicle.slots do
			if seenSlots[slot] then
				reportVehicle(`slot {slot} is listed twice`)
			end
			seenSlots[slot] = true
		end

		for name, value in vehicle.dimensions :: { [string]: number } do
			if not isPositive(value) then
				reportVehicle(`dimensions.{name} must be positive`)
			end
		end
		if vehicle.dimensions.wheelbase >= vehicle.dimensions.length then
			reportVehicle("dimensions.wheelbase must be shorter than length")
		end
		for name, value in vehicle.performance :: { [string]: number } do
			if not isPositive(value) then
				reportVehicle(`performance.{name} must be positive`)
			end
		end

		local unlock = vehicle.unlock
		if unlock.kind == "Starter" then
			hasStarter = true
		elseif not isWholePositive(unlock.price) or not isWholePositive(unlock.minLevel) then
			reportVehicle("unlock price and minLevel must be positive whole numbers")
		end
	end

	if not hasStarter then
		report("at least one vehicle must be a Starter, or new players own nothing")
	end
end

local function validateParts(parts: Parts, vehicles: Vehicles, report: (string) -> ())
	for key, part in parts do
		if part.id ~= key then
			report(`part {key}: id "{part.id}" does not match its key`)
		end
		if not isText(part.displayName) then
			report(`part {key}: displayName is missing or empty`)
		end

		local fitsAny = false
		for _, vehicle in vehicles do
			if PartRules.fits(part, vehicle) then
				fitsAny = true
			end
		end
		if not fitsAny then
			report(`part {key}: fits no vehicle`)
		end
	end

	for key, vehicle in vehicles do
		for slot, partId in vehicle.stockParts do
			local part = parts[partId]
			if not table.find(vehicle.slots, slot :: Types.PartSlot) then
				report(`vehicle {key}: stockParts names {slot}, which is not in slots`)
			elseif not part then
				report(`vehicle {key}: stock part "{partId}" does not exist`)
			elseif part.slot ~= slot or not PartRules.fits(part, vehicle) then
				report(`vehicle {key}: stock part "{partId}" does not fit {slot}`)
			end
		end
	end
end

-- Without an entry here, a slot would silently have no tab in the customization panel.
local function validateSlots(slots: Slots, parts: Parts, vehicles: Vehicles, report: (string) -> ())
	local listed: { [string]: boolean } = {}
	local labels: { [string]: boolean } = {}
	for _, entry in slots do
		if listed[entry.slot] then
			report(`slot {entry.slot}: listed twice in SlotConfig`)
		end
		listed[entry.slot] = true

		if not isText(entry.label) then
			report(`slot {entry.slot}: label is missing or empty`)
		elseif labels[entry.label] then
			report(`slot {entry.slot}: label "{entry.label}" is already used`)
		else
			labels[entry.label] = true
		end
	end

	local missing: { [string]: boolean } = {}
	for _, vehicle in vehicles do
		for _, slot in vehicle.slots do
			missing[slot] = not listed[slot]
		end
	end
	for _, part in parts do
		missing[part.slot] = not listed[part.slot]
	end
	for slot, isMissing in missing do
		if isMissing then
			report(`slot {slot}: has no entry in SlotConfig`)
		end
	end
end

local function validateSuspension(
	suspensions: Suspensions,
	vehicles: Vehicles,
	report: (string) -> ()
)
	for key, preset in suspensions do
		if not isText(preset.displayName) then
			report(`suspension {key}: displayName is missing or empty`)
		end
		local camber: unknown = preset.camber
		if type(camber) ~= "number" or not (camber >= 0 and camber <= MAX_CAMBER) then
			report(`suspension {key}: camber must be from 0 to {MAX_CAMBER} degrees`)
		end
	end

	for key, vehicle in vehicles do
		-- Further than this, the body would leave its wheels behind.
		local limit = vehicle.dimensions.wheelDiameter / 2
		local seen: { [string]: boolean } = {}
		for _, name in vehicle.suspensionPresets do
			if seen[name] then
				report(`vehicle {key}: suspension {name} is listed twice`)
			end
			seen[name] = true

			local preset = suspensions[name]
			local rideHeight: unknown = preset and preset.rideHeight
			if not preset then
				report(`vehicle {key}: suspension {name} has no entry in SuspensionConfig`)
			elseif type(rideHeight) ~= "number" or not (math.abs(rideHeight) < limit) then
				report(`vehicle {key}: suspension {name} must move it less than {limit} studs`)
			end
		end
	end
end

local function hasEligibleVehicle(theme: Types.ThemeDefinition, vehicles: Vehicles): boolean
	local categories = theme.eligibleCategories
	for _, vehicle in vehicles do
		if #categories == 0 or table.find(categories, vehicle.category) then
			return true
		end
	end
	return false
end

local function validateThemes(themes: Themes, vehicles: Vehicles, report: (string) -> ())
	if next(themes) == nil then
		report("at least one theme is required")
	end

	for key, theme in themes do
		local function reportTheme(problem: string)
			report(`theme {key}: {problem}`)
		end

		if theme.id ~= key then
			reportTheme(`id "{theme.id}" does not match its key`)
		end
		if not isWholePositive(theme.budget) then
			reportTheme("budget must be a positive whole number")
		end
		if not isPositive(theme.customizationSeconds) then
			reportTheme("customizationSeconds must be positive")
		end
		if not isPositive(theme.rewardMultiplier) then
			reportTheme("rewardMultiplier must be positive")
		end
		for _, field in { "displayName", "description", "environmentId" } do
			if not isText((theme :: any)[field]) then
				reportTheme(`{field} is missing or empty`)
			end
		end
		if not hasEligibleVehicle(theme, vehicles) then
			reportTheme("no vehicle in VehicleConfig is eligible")
		end
	end
end

function ConfigValidator.validate(
	game: GameRules,
	vehicles: Vehicles,
	themes: Themes,
	parts: Parts,
	slots: Slots,
	suspensions: Suspensions
): { string }
	local problems: { string } = {}
	local function report(problem: string)
		table.insert(problems, problem)
	end

	validateGame(game, report)
	validateVehicles(vehicles, report)
	validateThemes(themes, vehicles, report)
	validateParts(parts, vehicles, report)
	validateSlots(slots, parts, vehicles, report)
	validateSuspension(suspensions, vehicles, report)

	table.sort(problems)
	return problems
end

return ConfigValidator
