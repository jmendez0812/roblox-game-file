/**
 * Every number that shapes the Arcfire GT lives here.
 *
 * Units are Roblox studs (1 stud ≈ 0.28 m), so an exported model needs no rescaling.
 * Axes match Roblox: +Y is up, the nose points to -Z, the car's right side is +X.
 * The ground is y = 0 and the car is centred on x = 0 and on the middle of the wheelbase.
 */

export const VEHICLE = {
	id: "arcfire_gt_01",
	name: "Arcfire GT",
	description: "Fictional widebody track coupe for Automotive Showdown. Original design, no real brand.",
};

export const DIM = {
	noseZ: -8.15,
	tailZ: 8.45,
	frontAxleZ: -4.8,
	rearAxleZ: 4.8,
	tireRadius: 1.26,
	rimRadius: 0.93,
	tireWidth: 1.12,
	archRadius: 1.44,
	// Wheel centre x for each fender option. Widebody pushes the wheels out under the flares.
	track: { widebody: 2.92, stock: 2.6 },
	flareOuter: 3.55,
};

/**
 * Body keyframes: [z, value]. A monotone cubic runs through them, so the surface is smooth and
 * never overshoots. z runs from the nose (-8.15) to the tail (8.45).
 */
export const BODY_KEYS = {
	// Half width at the shoulder, the widest line of the body.
	w: [
		[-8.15, 2.5], [-7.9, 2.86], [-7.4, 3.04], [-6.2, 3.13], [-4.8, 3.17], [-2.6, 3.1],
		[0, 3.06], [2.4, 3.12], [4.8, 3.2], [6.6, 3.16], [7.7, 3.04], [8.25, 2.82], [8.45, 2.62],
	],
	// Height of the shoulder line.
	ysh: [
		[-8.15, 2.05], [-7.4, 2.4], [-6.0, 2.72], [-4.8, 2.8], [-2.6, 2.78], [0, 2.74],
		[2.6, 2.8], [4.8, 2.92], [6.8, 2.92], [8.45, 2.72],
	],
	// Centreline height of the top surface: hood, cowl, the floor under the cabin, deck lid.
	yTop: [
		[-8.15, 2.58], [-7.8, 2.8], [-7.0, 2.96], [-5.0, 3.1], [-2.6, 3.3], [0, 3.36],
		[4.0, 3.44], [6.4, 3.5], [7.7, 3.56], [8.25, 3.62], [8.45, 3.42],
	],
	// Half width of the top surface; outside it the side curves down to the shoulder.
	xs: [
		[-8.15, 1.95], [-7.6, 2.4], [-6.4, 2.62], [-4.8, 2.72], [-2.6, 2.74], [0, 2.72],
		[3, 2.8], [5, 2.84], [7.2, 2.72], [8.45, 2.3],
	],
	// Lowest line of the body: the bumper bottoms and the sills.
	sill: [
		[-8.15, 0.98], [-7.6, 0.78], [-6.4, 0.66], [-4.8, 0.6], [0, 0.58], [4.8, 0.6],
		[6.6, 0.68], [7.8, 0.86], [8.45, 1.05],
	],
	// How far the top surface drops from the centreline to its edge.
	crown: [[-8.15, 0.1], [-5, 0.13], [-2.6, 0.12], [3, 0.08], [8.45, 0.1]],
	// The raised power dome down the middle of the hood.
	bulge: [[-8.15, 0], [-7.2, 0.04], [-5.5, 0.09], [-3.0, 0.08], [-2.4, 0], [8.45, 0]],
	// Fender peaks: the crests that run over the front wheels and the rear haunches.
	peak: [
		[-8.15, 0.02], [-6.8, 0.1], [-4.8, 0.15], [-3.0, 0.08], [-1.5, 0.02], [2.0, 0.03],
		[4.6, 0.11], [6.6, 0.09], [8.45, 0.03],
	],
};

/** The greenhouse: windshield, roof, fastback glass and sail panels. */
export const CABIN_KEYS = {
	zStart: -2.55, // windshield base
	zWindshieldTop: -0.35,
	zRoofEnd: 2.45, // rear glass starts here
	zEnd: 6.35, // rear glass meets the deck lid
	zQuarterEnd: 3.75, // louvered quarter window ends here
	roofY: [
		[-2.55, 3.28], [-1.6, 3.88], [-0.35, 4.6], [0.9, 4.74], [2.45, 4.62], [3.8, 4.3],
		[5.1, 3.92], [6.35, 3.52],
	],
	// Half width where the greenhouse meets the body.
	baseHalfWidth: [[-2.55, 2.55], [-0.8, 2.66], [1.2, 2.7], [3.5, 2.66], [5.5, 2.52], [6.35, 2.4]],
	// Squareness of the greenhouse section (2 = ellipse, higher = boxier).
	squareness: [[-2.55, 2.4], [-0.35, 3.0], [2.0, 3.1], [6.35, 2.6]],
	tumblehome: 0.2,
};

/** Panel split lines on the body (z values). */
export const SPLITS = {
	bumperFront: -6.5,
	cowl: -2.55,
	doorFront: -2.3,
	doorRear: 1.95,
	deck: 6.35,
	bumperRear: 6.55,
};

/**
 * Profile parameter s runs once around half a cross-section: 0 is the floor centreline,
 * 1 is the top centreline. These are the borders between its regions.
 */
export const PROFILE = {
	floorEnd: 0.07,
	wellWallEnd: 0.12,
	wellTopEnd: 0.18,
	lowerSideEnd: 0.46,
	upperSideEnd: 0.7,
	hoodEdge: 0.76,
};

/** Mesh density. "roblox" keeps the whole car near the 20k-triangle game budget. */
export const QUALITY = {
	high: { label: "Showroom", density: 1.0, wheelSegments: 56, tireRings: 1, rivets: true },
	roblox: { label: "Roblox budget", density: 0.42, wheelSegments: 20, tireRings: 0, rivets: false },
};

export const PAINT_PRESETS = [
	{ id: "quicksilver", label: "Quicksilver", color: "#a3a9b0" },
	{ id: "gunmetal", label: "Gunmetal", color: "#4a4f56" },
	{ id: "pearl", label: "Pearl White", color: "#e9e9e4" },
	{ id: "obsidian", label: "Obsidian", color: "#141518" },
	{ id: "abyss", label: "Abyss Blue", color: "#1d3b6e" },
	{ id: "ember", label: "Ember Red", color: "#a3121d" },
	{ id: "volt", label: "Volt Green", color: "#7fc31c" },
	{ id: "solar", label: "Solar Orange", color: "#e2620f" },
];

export const PAINT_FINISHES = {
	metallic: { label: "Metallic", metalness: 0.72, roughness: 0.3, clearcoat: 1.0, clearcoatRoughness: 0.1 },
	gloss: { label: "Gloss", metalness: 0.08, roughness: 0.2, clearcoat: 1.0, clearcoatRoughness: 0.08 },
	satin: { label: "Satin", metalness: 0.45, roughness: 0.5, clearcoat: 0.25, clearcoatRoughness: 0.4 },
	matte: { label: "Matte", metalness: 0.15, roughness: 0.82, clearcoat: 0.0, clearcoatRoughness: 1.0 },
};

export const WHEEL_PRESETS = ["#2b2f35", "#0f1012", "#b9bec4", "#8a6a3a", "#e8e8e8", "#1f6fd1"];
export const CALIPER_PRESETS = ["#c8102e", "#f2c200", "#1f6fd1", "#16a34a", "#e8e8e8", "#141414"];
export const LIGHT_PRESETS = ["#3fe6ff", "#ffffff", "#ffd27a", "#8a7bff", "#53ff9a", "#ff3df0"];

/** What each customization slot can be. The first entry is the factory part. */
export const OPTIONS = {
	frontBumper: [
		{ id: "track", label: "Track" },
		{ id: "street", label: "Street" },
	],
	hood: [
		{ id: "vented", label: "Vented" },
		{ id: "scoop", label: "Ram scoop" },
		{ id: "clean", label: "Clean" },
	],
	fenders: [
		{ id: "widebody", label: "Widebody" },
		{ id: "stock", label: "Stock" },
	],
	sideSkirts: [
		{ id: "aero", label: "Aero blade" },
		{ id: "slim", label: "Slim" },
		{ id: "none", label: "None" },
	],
	rearBumper: [
		{ id: "diffuser", label: "Race diffuser" },
		{ id: "street", label: "Street" },
	],
	exhaust: [
		{ id: "quad", label: "Quad" },
		{ id: "dual", label: "Dual" },
		{ id: "center", label: "Centre" },
	],
	spoiler: [
		{ id: "gt", label: "GT wing" },
		{ id: "ducktail", label: "Ducktail" },
		{ id: "none", label: "None" },
	],
	wheels: [
		{ id: "strata", label: "Strata 9" },
		{ id: "vortex", label: "Vortex 6×2" },
		{ id: "monoblock", label: "Monoblock 5" },
	],
};

export const DEFAULT_STATE = {
	quality: "high",
	paintColor: "#a3a9b0",
	paintFinish: "metallic",
	wheelColor: "#2b2f35",
	caliperColor: "#c8102e",
	windowTint: 0.7,
	frontBumper: "track",
	hood: "vented",
	fenders: "widebody",
	sideSkirts: "aero",
	rearBumper: "diffuser",
	exhaust: "quad",
	spoiler: "gt",
	wheels: "strata",
	headlightColor: "#3fe6ff",
	lightIntensity: 1.0,
	underglow: false,
	underglowColor: "#3fe6ff",
};
