--[[
	Paint finishes and the colors offered to players.

	A finish listed in Types but missing here is not available yet. `material` is an
	Enum.Material name, kept as text so this file can be tested outside Roblox.
]]

local Types = require("../Types")

export type FinishStyle = { displayName: string, material: string, reflectance: number }
export type Swatch = { name: string, colorHex: string }

local finishes: { [string]: FinishStyle } = {
	Gloss = { displayName = "Gloss", material = "SmoothPlastic", reflectance = 0.17 },
	Metallic = { displayName = "Metallic", material = "Metal", reflectance = 0.27 },
	Pearlescent = { displayName = "Pearl", material = "SmoothPlastic", reflectance = 0.21 },
	Matte = { displayName = "Matte", material = "Plastic", reflectance = 0 },
}

local finishOrder: { Types.PaintFinish } = { "Gloss", "Metallic", "Matte", "Pearlescent" }

local swatches: { Swatch } = {
	{ name = "Frost White", colorHex = "#F2F4F5" },
	{ name = "Silver", colorHex = "#D8DCE0" },
	{ name = "Gunmetal", colorHex = "#4A5058" },
	{ name = "Midnight Black", colorHex = "#0E0F12" },
	{ name = "Redline", colorHex = "#C8141E" },
	{ name = "Burnt Orange", colorHex = "#E2571E" },
	{ name = "Sunburst", colorHex = "#F5B81C" },
	{ name = "Acid Lime", colorHex = "#A6D51F" },
	{ name = "Forest", colorHex = "#1F5A37" },
	{ name = "Seafoam", colorHex = "#5CC9A7" },
	{ name = "Electric Cyan", colorHex = "#17B5D8" },
	{ name = "Rally Blue", colorHex = "#1B4FD6" },
	{ name = "Deep Navy", colorHex = "#14234F" },
	{ name = "Violet", colorHex = "#6A35C9" },
	{ name = "Hot Pink", colorHex = "#E83E8C" },
	{ name = "Desert Tan", colorHex = "#B79B6C" },
}

return { finishes = finishes, finishOrder = finishOrder, swatches = swatches }
