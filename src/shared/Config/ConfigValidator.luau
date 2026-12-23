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
type Handlings = { [string]: Types.HandlingDefinition }
type Themes = { [string]: Types.ThemeDefinition }
type DevTools = typeof(require("./DevToolsConfig"))
type Playtest = { unlockAllVehicles: boolean }
type Driving = {
	enabled: boolean,
	maxExitStepUp: number,
	climbAssist: number,
	climbAssistSpeed: number,
	resetHoldBaseSeconds: number,
	resetHoldPingMultiplier: number,
	resetHoldMaxSeconds: number,
	movementSpeedFactor: number,
	movementSpeedMargin: number,
	movementDistanceSlack: number,
	maxVerticalSpeed: number,
	verticalDistanceSlack: number,
}

type GameRules = {
	match: { minPlayers: number, maxPlayers: number, showcaseGroupSize: number },
	phaseSeconds: { [string]: number },
	matchmaking: {
		minPlayers: number,
		targetPlayers: number,
		maxPlayers: number,
		fillSeconds: number,
		targetReachedSeconds: number,
		matchFoundSeconds: number,
		terminalReach: number,
	},
	progression: { experiencePerLevel: number },
	lobby: { featuredVehicleId: string, turntableDegreesPerSecond: number },
	voting: { minRating: number, maxRating: number, weights: { [string]: number } },
}

local WEIGHT_TOLERANCE = 1e-6
local MAX_CAMBER = 15

-- Every driving number and its limits. Past these the physics stops working, not just feeling good.
local HANDLING_LIMITS: { [string]: { [string]: { number } } } = {
	engine = {
		maxSpeed = { 20, 400 },
		maxReverseSpeed = { 5, 100 },
		acceleration = { 1, 200 },
		frontDrive = { 0, 1 },
		shiftSeconds = { 0, 1 },
		idleRpm = { 100, 5000 },
		peakRpm = { 500, 20000 },
		redlineRpm = { 1000, 20000 },
		throttleResponse = { 0.5, 50 },
		engineBraking = { 0, 50 },
	},
	brakes = {
		force = { 1, 400 },
		frontBias = { 0, 1 },
		handbrakeForce = { 0, 400 },
		response = { 0.5, 50 },
	},
	steering = {
		maxAngle = { 5, 60 },
		sensitivity = { 0.2, 3 },
		response = { 0.5, 50 },
		returnResponse = { 0.5, 50 },
	},
	suspension = {
		-- Stiffer springs shake at the frame rate of a slow phone.
		stiffness = { 1, 5 },
		damping = { 0.1, 1 },
		bumpTravel = { 0.1, 3 },
		antiRoll = { 0, 2 },
	},
	tires = {
		frontGrip = { 0.05, 2 },
		rearGrip = { 0.05, 2 },
		peakSlip = { 1, 30 },
		slidingGrip = { 0.1, 1 },
		handbrakeGrip = { 0.05, 1 },
	},
	stability = {
		yawDamping = { 0, 20 },
		airLevelling = { 0, 50 },
	},
}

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

	local queue = game.matchmaking
	for _, name in { "minPlayers", "targetPlayers", "maxPlayers" } do
		if not isWholePositive((queue :: any)[name]) then
			report(`matchmaking.{name} must be a positive whole number`)
		end
	end
	for _, name in { "fillSeconds", "targetReachedSeconds", "matchFoundSeconds", "terminalReach" } do
		if not isPositive((queue :: any)[name]) then
			report(`matchmaking.{name} must be positive`)
		end
	end
	if queue.minPlayers < match.minPlayers then
		report("matchmaking.minPlayers must be at least match.minPlayers")
	end
	if queue.minPlayers > queue.targetPlayers or queue.targetPlayers > queue.maxPlayers then
		report("matchmaking needs minPlayers <= targetPlayers <= maxPlayers")
	end
	if queue.maxPlayers > match.maxPlayers then
		report("matchmaking.maxPlayers must not exceed match.maxPlayers")
	end
	if queue.targetReachedSeconds > queue.fillSeconds then
		report("matchmaking.targetReachedSeconds must not exceed matchmaking.fillSeconds")
	end

	if not isWholePositive(game.progression.experiencePerLevel) then
		report("progression.experiencePerLevel must be a positive whole number")
	end
	if not isPositive(game.lobby.turntableDegreesPerSecond) then
		report("lobby.turntableDegreesPerSecond must be positive")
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

local function validateHandling(
	handlings: Handlings,
	vehicles: Vehicles,
	playtest: Playtest,
	enabled: boolean,
	report: (string) -> ()
)
	if type(playtest.unlockAllVehicles) ~= "boolean" then
		report("playtest.unlockAllVehicles must be true or false")
	end
	for key, handling in handlings do
		local function reportHandling(problem: string)
			report(`handling {key}: {problem}`)
		end
		local function check(name: string, value: unknown, low: number, high: number)
			if type(value) ~= "number" or not (value >= low and value <= high) then
				reportHandling(`{name} must be from {low} to {high}`)
			end
		end

		if not vehicles[key] then
			reportHandling("no vehicle has this id")
		end
		check("mass", handling.mass, 100, 6000)
		check("centerOfMassHeight", handling.centerOfMassHeight, 0.1, 5)
		check("frontWeight", handling.frontWeight, 0.3, 0.7)
		for section, limits in HANDLING_LIMITS do
			local values = (handling :: any)[section]
			for name, range in limits do
				check(`{section}.{name}`, values and values[name], range[1], range[2])
			end
		end

		local engine: any = handling.engine or {}
		local ratios = engine.gearRatios
		if type(ratios) ~= "table" or #ratios == 0 then
			reportHandling("engine.gearRatios must list at least one gear")
		else
			for gear, ratio in ratios do
				if not isPositive(ratio) or (gear > 1 and ratio >= ratios[gear - 1]) then
					reportHandling("engine.gearRatios must be positive and get smaller")
					break
				end
			end
		end
		local idle, peak, redline = engine.idleRpm or 0, engine.peakRpm or 0, engine.redlineRpm or 0
		if not (idle < peak and peak < redline) then
			reportHandling("engine rpm must rise from idle to peak to redline")
		end
	end

	for key, vehicle in vehicles do
		local isUsable = vehicle.unlock.kind == "Starter" or playtest.unlockAllVehicles
		if enabled and isUsable and not handlings[key] then
			report(`vehicle {key}: players can use it, so it needs an entry in HandlingConfig`)
		end
	end
end

local function validateDriving(driving: Driving, report: (string) -> ())
	local function check(name: string, value: unknown, low: number, high: number)
		if type(value) ~= "number" or not (value >= low and value <= high) then
			report(`driving.{name} must be from {low} to {high}`)
		end
	end

	check("maxExitStepUp", driving.maxExitStepUp, 0.5, 5)
	check("climbAssist", driving.climbAssist, 0, 1)
	check("climbAssistSpeed", driving.climbAssistSpeed, 5, 60)
	check("resetHoldBaseSeconds", driving.resetHoldBaseSeconds, 0.1, 1)
	check("resetHoldPingMultiplier", driving.resetHoldPingMultiplier, 1, 4)
	check("resetHoldMaxSeconds", driving.resetHoldMaxSeconds, 1, 5)
	check("movementSpeedFactor", driving.movementSpeedFactor, 1, 1.2)
	check("movementSpeedMargin", driving.movementSpeedMargin, 0, 30)
	check("movementDistanceSlack", driving.movementDistanceSlack, 0, 20)
	check("maxVerticalSpeed", driving.maxVerticalSpeed, 20, 100)
	check("verticalDistanceSlack", driving.verticalDistanceSlack, 0, 15)
	if driving.resetHoldMaxSeconds < driving.resetHoldBaseSeconds then
		report("driving.resetHoldMaxSeconds must not be below resetHoldBaseSeconds")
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
	suspensions: Suspensions,
	handlings: Handlings,
	driving: Driving,
	playtest: Playtest
): { string }
	local problems: { string } = {}
	local function report(problem: string)
		table.insert(problems, problem)
	end

	validateGame(game, report)
	if not vehicles[game.lobby.featuredVehicleId] then
		report(`lobby.featuredVehicleId "{game.lobby.featuredVehicleId}" is not a vehicle`)
	end
	validateVehicles(vehicles, report)
	validateThemes(themes, vehicles, report)
	validateParts(parts, vehicles, report)
	validateSlots(slots, parts, vehicles, report)
	validateSuspension(suspensions, vehicles, report)
	validateHandling(handlings, vehicles, playtest, driving.enabled, report)
	validateDriving(driving, report)

	table.sort(problems)
	return problems
end

-- Separate from `validate`, because a mistake here must switch off the developer tools, not the game.
function ConfigValidator.validateDevTools(tools: DevTools): { string }
	local problems: { string } = {}
	local function check(name: string, value: unknown, low: number, high: number)
		if type(value) ~= "number" or value ~= value or value < low or value > high then
			table.insert(problems, `devTools.{name} must be from {low} to {high}`)
		end
	end

	for _, name in
		{
			"EnableDevToolkit",
			"EnableDevOverlay",
			"EnablePlaytestFeedback",
			"EnableAutomatedTestTools",
			"EnableExternalFeedbackWebhook",
		}
	do
		if type((tools :: any)[name]) ~= "boolean" then
			table.insert(problems, `devTools.{name} must be true or false`)
		end
	end

	local recorder, limits = tools.recorder, tools.report
	check("recorder.seconds", recorder.seconds, 1, 30)
	check("recorder.samplesPerSecond", recorder.samplesPerSecond, 1, 20)
	check("report.minDescription", limits.minDescription, 1, 100)
	check("report.maxDescription", limits.maxDescription, 100, 2000)
	check("report.maxDetails", limits.maxDetails, 100, 2000)
	check("report.maxLogLines", limits.maxLogLines, 0, 50)
	check("report.maxLogLength", limits.maxLogLength, 40, 500)
	check("report.nearbyRadius", limits.nearbyRadius, 1, 50)
	check("report.maxNearby", limits.maxNearby, 0, 20)
	check("report.keptOnServer", limits.keptOnServer, 1, 500)
	check("report.reviewDays", limits.reviewDays, 1, 30)
	check("report.saveAttempts", limits.saveAttempts, 1, 6)
	-- Clients can read this file, so it may hold the secret's name but never an address.
	if not isText(limits.webhookSecret) or string.find(limits.webhookSecret, "[^%w_]") then
		table.insert(problems, "devTools.report.webhookSecret must be a secret's name, not a value")
	end

	local seen: { [string]: boolean } = {}
	for _, tunable in tools.tunables do
		local isRange = tunable.min >= 0
			and tunable.min < 1
			and tunable.max > 1
			and tunable.max <= 3
		if not isRange then
			table.insert(problems, `devTools.tunables.{tunable.key}: its range must include 1`)
		end
		if seen[tunable.key] then
			table.insert(problems, `devTools.tunables.{tunable.key} is listed twice`)
		end
		seen[tunable.key] = true
	end
	return problems
end

return ConfigValidator
