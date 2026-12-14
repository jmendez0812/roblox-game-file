--[[
	Blockouts of the fittable parts, built around their own mounting point at the origin.

	Wheels lie along the X axis with their outer face toward +X. Spoilers rest on the trunk
	at Y = 0 and face the same way as the car, with the rear toward +Z. Each part follows
	the contract in docs/VEHICLE_ARCHITECTURE.md.
]]

local roblox = require("@lune/roblox")

local Kit = require("./ModelKit")

local CFrame, Instance, Vector3 = roblox.CFrame, roblox.Instance, roblox.Vector3

local PAINT: Kit.Style = { color = "#D8DCE0", reflectance = 0.12 }
local TRIM: Kit.Style = { color = "#15171A" }
local CARBON: Kit.Style = { color = "#1B1D21", reflectance = 0.1 }
local RUBBER: Kit.Style = { color = "#17181A", material = "Rubber" }
local ALLOY: Kit.Style = { color = "#AEB4BA", material = "Metal", reflectance = 0.15 }
local BRIGHT: Kit.Style = { color = "#E6E9EC", material = "Metal", reflectance = 0.2 }
local BRONZE: Kit.Style = { color = "#9A6A35", material = "Metal", reflectance = 0.15 }

local RADIUS = 1.1
local WIDTH = 0.78
local CENTER = Vector3.zero

local function painted(part: any): any
	part:AddTag("Paintable")
	return part
end

local function tire(rim: Kit.Style): { any }
	return {
		Kit.wheelCylinder("Tire", WIDTH, RADIUS * 2, CENTER, RUBBER),
		Kit.wheelCylinder("Lip", WIDTH + 0.02, 1.72, CENTER, rim),
		Kit.wheelCylinder("Barrel", WIDTH + 0.04, 1.58, CENTER, TRIM),
	}
end

-- A bar from `from` to `to` studs out from the hub, turned to `degrees`.
local function spoke(
	name: string,
	from: number,
	to: number,
	thickness: number,
	degrees: number,
	style: Kit.Style
): any
	local depth = WIDTH / 2 + 0.05
	local half = thickness / 2
	local bar = Kit.block(name, { -depth, depth }, { from, to }, { -half, half }, style)
	bar.CFrame = CFrame.Angles(math.rad(degrees), 0, 0) * bar.CFrame
	return bar
end

local function hub(style: Kit.Style): any
	return Kit.wheelCylinder("Hub", WIDTH + 0.14, 0.42, CENTER, style)
end

local builders: { [string]: () -> { any } } = {
	wheels_hoshi_stock = function()
		local parts = tire(TRIM)
		table.insert(parts, hub(ALLOY))
		for index = 1, 3 do
			table.insert(parts, spoke(`Spoke{index}`, -0.78, 0.78, 0.2, index * 60, ALLOY))
		end
		return parts
	end,

	wheels_apex_five = function()
		local parts = tire(BRIGHT)
		table.insert(parts, hub(TRIM))
		for index = 1, 5 do
			table.insert(parts, spoke(`Spoke{index}`, 0.1, 0.8, 0.34, index * 72, BRIGHT))
		end
		return parts
	end,

	wheels_bronze_eight = function()
		local parts = tire(BRONZE)
		table.insert(parts, hub(BRONZE))
		for index = 1, 4 do
			table.insert(parts, spoke(`Spoke{index}`, -0.8, 0.8, 0.13, index * 45, BRONZE))
		end
		return parts
	end,

	wheels_aero_disc = function()
		local parts = tire(BRIGHT)
		table.insert(parts, Kit.wheelCylinder("Disc", WIDTH + 0.08, 1.5, CENTER, BRIGHT))
		table.insert(parts, Kit.wheelCylinder("Cap", WIDTH + 0.12, 0.5, CENTER, TRIM))
		for index = 1, 3 do
			-- Dark slots near the edge of the disc.
			local slot = spoke(`Slot{index}`, 0.45, 0.64, 0.5, index * 120, TRIM)
			table.insert(parts, slot)
		end
		return parts
	end,

	spoiler_hoshi_stock = function()
		return {
			painted(Kit.wedge("DuckTail", { -2.6, 2.6 }, { 0, 0.25 }, { -0.1, 0.8 }, PAINT)),
		}
	end,

	spoiler_street_wing = function()
		return {
			painted(Kit.wedge("Blade", { -2.65, 2.65 }, { 0.5, 0.68 }, { 0, 0.85 }, PAINT)),
			painted(Kit.block("PostLeft", { -2.2, -2 }, { 0, 0.52 }, { 0.25, 0.65 }, PAINT)),
			painted(Kit.block("PostRight", { 2, 2.2 }, { 0, 0.52 }, { 0.25, 0.65 }, PAINT)),
		}
	end,

	spoiler_gt_wing = function()
		return {
			Kit.wedge("Blade", { -2.95, 2.95 }, { 1.25, 1.42 }, { 0, 1.05 }, CARBON),
			Kit.block("StandLeft", { -1.35, -1.23 }, { 0, 1.3 }, { 0.2, 0.75 }, TRIM),
			Kit.block("StandRight", { 1.23, 1.35 }, { 0, 1.3 }, { 0.2, 0.75 }, TRIM),
			painted(Kit.block("EndLeft", { -3.03, -2.93 }, { 1, 1.65 }, { -0.1, 1.15 }, PAINT)),
			painted(Kit.block("EndRight", { 2.93, 3.03 }, { 1, 1.65 }, { -0.1, 1.15 }, PAINT)),
		}
	end,
}

local function build(id: string): any
	local model: any = Instance.new("Model")
	model.Name = id
	-- Without a PrimaryPart, the pivot is the mounting point.
	model.WorldPivot = CFrame.new()
	for _, part in builders[id]() do
		Kit.makeCosmetic(part)
		part.Parent = model
	end
	return model
end

local builds: { [string]: () -> any } = {}
for id in builders do
	builds[id] = function()
		return build(id)
	end
end

return builds
