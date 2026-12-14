--[[
	Helpers for describing simple models by their extents instead of centre and size.
	Extents are { min, max } in studs. X is width, Y is height, Z is length.
]]

local roblox = require("@lune/roblox")

local CFrame, Color3, Enum, Instance, Vector3 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.Vector3

export type Range = { number }
export type Style =
	{ color: string, material: string?, reflectance: number?, transparency: number? }

local ModelKit = {}

local function applyStyle(part: any, style: Style)
	part.Color = Color3.fromHex(style.color)
	part.Material = (Enum.Material :: any)[style.material or "SmoothPlastic"]
	part.Reflectance = style.reflectance or 0
	part.Transparency = style.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function middle(range: Range): number
	return (range[1] + range[2]) / 2
end

function ModelKit.part(
	className: string,
	name: string,
	x: Range,
	y: Range,
	z: Range,
	style: Style
): any
	local part: any = Instance.new(className :: any)
	part.Name = name
	part.Size = Vector3.new(x[2] - x[1], y[2] - y[1], z[2] - z[1])
	part.CFrame = CFrame.new(middle(x), middle(y), middle(z))
	applyStyle(part, style)
	return part
end

function ModelKit.block(name: string, x: Range, y: Range, z: Range, style: Style): any
	return ModelKit.part("Part", name, x, y, z, style)
end

-- A slope that is low at the -Z end and full height at the +Z end.
-- `reversed` puts the full height at the -Z end instead.
function ModelKit.wedge(
	name: string,
	x: Range,
	y: Range,
	z: Range,
	style: Style,
	reversed: boolean?
): any
	local part = ModelKit.part("WedgePart", name, x, y, z, style)
	if reversed then
		part.CFrame = part.CFrame * CFrame.Angles(0, math.pi, 0)
	end
	return part
end

-- A cylinder lying along the X axis, like a wheel.
function ModelKit.wheelCylinder(
	name: string,
	width: number,
	diameter: number,
	position: any,
	style: Style
): any
	local part: any = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(width, diameter, diameter)
	part.CFrame = CFrame.new(position)
	applyStyle(part, style)
	return part
end

-- Cosmetic parts never affect physics or get in the way of clicks and raycasts.
function ModelKit.makeCosmetic(part: any)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

function ModelKit.folder(name: string, parent: any): any
	local folder: any = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

return ModelKit
