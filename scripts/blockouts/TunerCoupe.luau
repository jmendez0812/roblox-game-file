--[[
	Blockout of the Hoshi RS: an original compact coupe built from simple parts.
	It follows the contract in docs/VEHICLE_ARCHITECTURE.md and will be replaced by a
	finished mesh. The nose points toward -Z and the ground is at Y = 0.
]]

local roblox = require("@lune/roblox")

local Kit = require("./ModelKit")

local CFrame, Instance, Vector3 = roblox.CFrame, roblox.Instance, roblox.Vector3

local PAINT: Kit.Style = { color = "#D8DCE0", reflectance = 0.12 }
local GLASS: Kit.Style = { color = "#11151B", reflectance = 0.25 }
local TRIM: Kit.Style = { color = "#15171A" }
local SEAM: Kit.Style = { color = "#24272B" }
local RUBBER: Kit.Style = { color = "#17181A", material = "Rubber" }
local ALLOY: Kit.Style = { color = "#AEB4BA", material = "Metal", reflectance = 0.15 }
local HEADLIGHT: Kit.Style = { color = "#E8F4FF", material = "Neon" }
local TAILLIGHT: Kit.Style = { color = "#E01B24", material = "Neon" }

local AXLE_Z = 4.5
local WHEEL_X = 2.68
local WHEEL_RADIUS = 1.1
local WHEEL_WIDTH = 0.78

local ATTACHMENTS = {
	FrontBumper = Vector3.new(0, 1.45, -6.6),
	RearBumper = Vector3.new(0, 1.5, 6.6),
	SideSkirts = Vector3.new(0, 0.7, 0),
	Spoiler = Vector3.new(0, 3.15, 6.7),
	Hood = Vector3.new(0, 2.95, -4.7),
	Exhaust = Vector3.new(1.7, 0.75, 7.4),
	FrontLeftWheel = Vector3.new(-WHEEL_X, WHEEL_RADIUS, -AXLE_Z),
	FrontRightWheel = Vector3.new(WHEEL_X, WHEEL_RADIUS, -AXLE_Z),
	RearLeftWheel = Vector3.new(-WHEEL_X, WHEEL_RADIUS, AXLE_Z),
	RearRightWheel = Vector3.new(WHEEL_X, WHEEL_RADIUS, AXLE_Z),
}

local function bodyPanels(): { any }
	local panels = {
		-- Lower body, with gaps left for the wheels.
		Kit.wedge("NoseLower", { -2.95, 2.95 }, { 1.45, 2.4 }, { -7.5, -6.6 }, PAINT),
		Kit.block("FrontBumper", { -2.95, 2.95 }, { 0.7, 1.45 }, { -7.5, -5.75 }, PAINT),
		Kit.block("FrontCorner", { -2.95, 2.95 }, { 1.45, 2.4 }, { -6.6, -5.75 }, PAINT),
		Kit.block("Doors", { -2.98, 2.98 }, { 0.75, 2.4 }, { -3.25, 3.25 }, PAINT),
		Kit.block("RearQuarter", { -3, 3 }, { 0.8, 2.4 }, { 5.75, 7.4 }, PAINT),

		-- Shoulder running over both wheel arches.
		Kit.block("Shoulder", { -3.05, 3.05 }, { 2.38, 2.72 }, { -6.6, 7.4 }, PAINT),
		Kit.wedge("NoseUpper", { -2.95, 2.95 }, { 2.4, 2.72 }, { -7.2, -6.6 }, PAINT),
		Kit.wedge("Hood", { -2.6, 2.6 }, { 2.72, 3.1 }, { -6.6, -2.4 }, PAINT),
		Kit.block("Trunk", { -2.6, 2.6 }, { 2.72, 3.05 }, { 4.6, 7.3 }, PAINT),
		Kit.wedge("DuckTail", { -2.6, 2.6 }, { 3.05, 3.3 }, { 6.5, 7.4 }, PAINT),

		-- Roof and pillars.
		Kit.block("Roof", { -2.15, 2.15 }, { 4.3, 4.5 }, { 0, 2.5 }, PAINT),
	}
	for side, sign in { Left = -1, Right = 1 } do
		local inner, outer = 2.1 * sign, 2.4 * sign
		local x = { math.min(inner, outer), math.max(inner, outer) }
		table.insert(panels, Kit.wedge(`APillar{side}`, x, { 2.72, 4.4 }, { -2.5, 0 }, PAINT))
		table.insert(
			panels,
			Kit.wedge(`CPillar{side}`, x, { 2.72, 4.4 }, { 2.5, 5.4 }, PAINT, true)
		)
		table.insert(panels, Kit.block(`RoofRail{side}`, x, { 4.2, 4.4 }, { 0, 2.5 }, PAINT))
	end
	for _, panel in panels do
		panel:AddTag("Paintable")
	end
	return panels
end

local function details(): { any }
	local parts = {
		Kit.block("Underbody", { -2.2, 2.2 }, { 0.55, 2.4 }, { -6.9, 6.9 }, TRIM),
		Kit.block("Splitter", { -3, 3 }, { 0.5, 0.7 }, { -7.65, -5.75 }, TRIM),
		Kit.block("Grille", { -1.9, 1.9 }, { 0.85, 1.35 }, { -7.54, -7.4 }, TRIM),
		Kit.block("Diffuser", { -2.3, 2.3 }, { 0.5, 0.95 }, { 6.6, 7.48 }, TRIM),
		Kit.block("Skirts", { -3.06, 3.06 }, { 0.5, 0.78 }, { -3.2, 3.2 }, TRIM),
		Kit.wedge("Windshield", { -2.1, 2.1 }, { 2.72, 4.35 }, { -2.4, 0 }, GLASS),
		Kit.block("SideGlass", { -2.32, 2.32 }, { 2.72, 4.22 }, { 0, 2.5 }, GLASS),
		Kit.wedge("RearGlass", { -2.1, 2.1 }, { 2.72, 4.35 }, { 2.5, 5.3 }, GLASS, true),
		Kit.block("DoorSeamFront", { -3, 3 }, { 0.8, 2.36 }, { -2.5, -2.44 }, SEAM),
		Kit.block("DoorSeamRear", { -3, 3 }, { 0.8, 2.36 }, { 2.3, 2.36 }, SEAM),
		Kit.block("TaillightBar", { -2.7, 2.7 }, { 1.95, 2.2 }, { 7.36, 7.46 }, TAILLIGHT),
	}
	for side, sign in { Left = -1, Right = 1 } do
		local function across(near: number, far: number): Kit.Range
			return { math.min(near * sign, far * sign), math.max(near * sign, far * sign) }
		end
		table.insert(
			parts,
			Kit.block(`Headlight{side}`, across(1.5, 2.8), { 1.5, 1.72 }, { -7.5, -7.2 }, HEADLIGHT)
		)
		table.insert(
			parts,
			Kit.block(`Mirror{side}`, across(2.4, 3.15), { 2.85, 3.2 }, { -1.5, -1.15 }, TRIM)
		)
		table.insert(
			parts,
			Kit.block(`Exhaust{side}`, across(1.5, 1.9), { 0.6, 0.9 }, { 7.3, 7.65 }, ALLOY)
		)
	end
	return parts
end

local function wheel(name: string, center: any): { any }
	local parts = {
		Kit.wheelCylinder(`{name}Tire`, WHEEL_WIDTH, WHEEL_RADIUS * 2, center, RUBBER),
		Kit.wheelCylinder(`{name}Barrel`, WHEEL_WIDTH + 0.03, 1.6, center, TRIM),
		Kit.wheelCylinder(`{name}Hub`, WHEEL_WIDTH + 0.12, 0.42, center, ALLOY),
	}
	for spoke = 1, 3 do
		local bar = Kit.block(
			`{name}Spoke{spoke}`,
			{ -0.43, 0.43 },
			{ -0.78, 0.78 },
			{ -0.1, 0.1 },
			ALLOY
		)
		bar.CFrame = CFrame.new(center) * CFrame.Angles(spoke * math.pi / 3, 0, 0)
		table.insert(parts, bar)
	end
	return parts
end

local function weldTo(root: any, part: any)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	local weld: any = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = root.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
end

local function build(): any
	local model: any = Instance.new("Model")
	model.Name = "tuner_coupe_01"

	local root = Kit.block(
		"Root",
		{ -3, 3 },
		{ 0.5, 4.4 },
		{ -7.5, 7.5 },
		{ color = "#FFFFFF", transparency = 1 }
	)
	root.Anchored = true
	root.CastShadow = false
	-- Puts the model's pivot on the ground, so placing it on a floor needs no offset.
	root.PivotOffset = CFrame.new(0, -root.CFrame.Position.Y, 0)
	root.Parent = model
	model.PrimaryPart = root

	for name, position in ATTACHMENTS do
		local attachment: any = Instance.new("Attachment")
		attachment.Name = name
		attachment.CFrame = CFrame.new(position - root.CFrame.Position)
		attachment.Parent = root
	end

	local body = Kit.folder("Body", model)
	for _, group in { bodyPanels(), details() } do
		for _, part in group do
			weldTo(root, part)
			part.Parent = body
		end
	end

	local wheels = Kit.folder("Wheels", model)
	for _, name in { "FrontLeftWheel", "FrontRightWheel", "RearLeftWheel", "RearRightWheel" } do
		for _, part in wheel(name, ATTACHMENTS[name]) do
			weldTo(root, part)
			part.Parent = wheels
		end
	end

	return model
end

return build
