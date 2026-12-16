--[[
	How each material name used in Blender (MATERIALS in art/kit.py) looks in Roblox.
	Paint is recolored in game, so its color here only shows until a build is applied.
]]

local Kit = require("../blockouts/ModelKit")

local styles: { [string]: Kit.Style } = {
	Paint = { color = "#D8DCE0", reflectance = 0.12 },
	Glass = { color = "#0B0F14", reflectance = 0.25, transparency = 0.15 },
	Window = { color = "#10161C", reflectance = 0.2, transparency = 0.45 },
	Leather = { color = "#8E2A1E" },
	Trim = { color = "#131517" },
	Carbon = { color = "#1A1C20", reflectance = 0.1 },
	Chrome = { color = "#C9CED3", reflectance = 0.5 },
	Alloy = { color = "#AEB4BA", material = "Metal", reflectance = 0.15 },
	AlloyDark = { color = "#3A3E44", material = "Metal", reflectance = 0.1 },
	Bronze = { color = "#9A6A35", material = "Metal", reflectance = 0.15 },
	Rubber = { color = "#151617", material = "Rubber" },
	Brake = { color = "#B3181E" },
	Headlight = { color = "#E8F4FF", material = "Neon" },
	Taillight = { color = "#E01B24", material = "Neon" },
	Indicator = { color = "#F08A1C" },
	-- The cyber cars (art/cars/cyber.py).
	Cyan = { color = "#5FE6FF", material = "Neon" },
	Amber = { color = "#FFA51F", material = "Neon" },
	ExhaustGlow = { color = "#FF5A14", material = "Neon" },
	Copper = { color = "#B8733A", material = "Metal", reflectance = 0.2 },
	Braid = { color = "#8D949B", material = "Metal", reflectance = 0.1 },
	Hose = { color = "#2D6CD8" },
}

return styles
