--[[
	Types shared by the server, the client and configuration.

	Anything that can be saved or sent over the network (VehicleBuild and its fields)
	uses only strings, numbers and tables, because DataStores cannot store Color3 or
	other Roblox datatypes.
]]

export type VehicleCategory =
	"Tuner"
	| "Sports"
	| "Supercar"
	| "Muscle"
	| "Luxury"
	| "SUV"
	| "Truck"
	| "OffRoad"
	| "Rally"
	| "Classic"

export type PaintFinish = "Gloss" | "Metallic" | "Matte" | "Chrome" | "Pearlescent"

-- A customization slot. Wheels are one slot: the same wheel part fills all four corners.
export type PartSlot =
	"FrontBumper"
	| "RearBumper"
	| "SideSkirts"
	| "Spoiler"
	| "Hood"
	| "Wheels"
	| "Exhaust"
	| "Lighting"
	| "Accessories"

export type SuspensionPreset = "Stock" | "Lowered" | "Slammed" | "Lifted"

export type Paint = {
	colorHex: string, -- "#RRGGBB"
	finish: PaintFinish,
}

-- The complete, serializable description of one customized vehicle.
export type VehicleBuild = {
	vehicleId: string,
	paint: Paint,
	parts: { [string]: string }, -- PartSlot to part id
	suspension: SuspensionPreset,
}

-- All distances are in studs.
export type VehicleDimensions = {
	length: number,
	width: number,
	height: number,
	wheelbase: number,
	wheelDiameter: number,
}

export type UnlockRequirement =
	{ kind: "Starter" }
	| {
		kind: "Purchase",
		price: number,
		minLevel: number,
	}

export type VehicleDefinition = {
	id: string,
	displayName: string,
	description: string,
	category: VehicleCategory,
	baseModelName: string,
	defaultPaint: Paint,
	defaultSuspension: SuspensionPreset,
	slots: { PartSlot },
	stockParts: { [string]: string }, -- PartSlot to the part fitted at the factory
	suspensionPresets: { SuspensionPreset },
	fitmentTags: { string },
	dimensions: VehicleDimensions,
	unlock: UnlockRequirement,
}

export type PartDefinition = {
	id: string,
	displayName: string,
	slot: PartSlot,
	fits: { string }, -- fitment tags; a vehicle needs at least one
}

export type SuspensionDefinition = {
	displayName: string,
	rideHeight: number, -- studs the body moves up from the factory height
	camber: number, -- degrees each wheel's top leans inward
}

-- How a vehicle drives. Each field is explained where it is set, in HandlingConfig.
export type EngineHandling = {
	maxSpeed: number,
	maxReverseSpeed: number,
	acceleration: number,
	frontDrive: number,
	gearRatios: { number },
	shiftSeconds: number,
	idleRpm: number,
	peakRpm: number,
	redlineRpm: number,
	throttleResponse: number,
	engineBraking: number,
}

export type BrakeHandling = {
	force: number,
	frontBias: number,
	handbrakeForce: number,
	response: number,
}

export type SteeringHandling = {
	maxAngle: number,
	sensitivity: number,
	response: number,
	returnResponse: number,
}

export type SuspensionHandling = {
	stiffness: number,
	damping: number,
	bumpTravel: number,
	antiRoll: number,
}

export type TireHandling = {
	frontGrip: number,
	rearGrip: number,
	peakSlip: number,
	slidingGrip: number,
	handbrakeGrip: number,
}

export type StabilityHandling = { yawDamping: number, airLevelling: number }

export type HandlingDefinition = {
	mass: number,
	centerOfMassHeight: number,
	frontWeight: number,
	engine: EngineHandling,
	brakes: BrakeHandling,
	steering: SteeringHandling,
	suspension: SuspensionHandling,
	tires: TireHandling,
	stability: StabilityHandling,
}

-- How a slot is presented to players.
export type SlotDefinition = {
	slot: PartSlot,
	label: string,
}

export type ThemeDefinition = {
	id: string,
	displayName: string,
	description: string,
	eligibleCategories: { VehicleCategory }, -- empty means every category
	allowedFinishes: { PaintFinish }, -- empty means every finish
	budget: number,
	customizationSeconds: number,
	environmentId: string,
	rewardMultiplier: number,
}

-- Where a driver stands after getting out, and the way they face.
export type ExitSpot = { x: number, y: number, z: number, facingX: number, facingZ: number }

-- Every remote function answers with one of these; errors are stable codes, not prose.
export type RemoteResult<T> = { ok: true, value: T } | { ok: false, error: string }

export type SessionInfo = {
	gameVersion: string,
	protocolVersion: number,
}

-- Where a matchmaking request came from. Both use the same queue.
export type QueueSource = "QuickPlay" | "Terminal"

-- The places in the lobby a player can travel to.
export type LobbyDestination = "Showroom" | "Garage"

-- What the menu shows about a player's progress. `isSaved` is false until player data exists
-- (Phase 5): every value then lasts only for this session.
export type PlayerProfile = {
	level: number,
	experience: number, -- within the current level
	experienceToNext: number,
	showCoins: number,
	matchesPlayed: number,
	wins: number,
	podiums: number,
	rank: string,
	isSaved: boolean,
}

-- Which developer and feedback tools a client should show. It grants nothing by itself.
export type ToolkitInfo = {
	isDeveloper: boolean,
	hasOverlay: boolean,
	hasTests: boolean,
	hasFeedback: boolean,
	build: string,
}

return nil
