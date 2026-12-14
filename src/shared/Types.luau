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

export type VehiclePerformance = {
	maxSpeed: number, -- studs per second
	acceleration: number, -- studs per second squared
	steerAngle: number, -- degrees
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
	performance: VehiclePerformance,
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

-- Every remote function answers with one of these; errors are stable codes, not prose.
export type RemoteResult<T> = { ok: true, value: T } | { ok: false, error: string }

export type SessionInfo = {
	gameVersion: string,
	protocolVersion: number,
}

return nil
