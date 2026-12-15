--[[
	The central garage: one detailing studio with a display bay for each player.

	- Each bay's -Z direction points at the aisle, which is the way its car will face.
	- Only the shell, the bays, the spawn and the guards can be hit. Everything else is decor
	  that raycasts and players ignore.
	- The guards are invisible. They keep players and the customization camera, which stops at
	  whatever its ray hits, clear of the wall fittings and below the ceiling fittings.
]]

local roblox = require("@lune/roblox")

local Kit = require("./ModelKit")

local CFrame, Color3, Enum, Instance, UDim2, Vector3 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.UDim2, roblox.Vector3

local BAYS_PER_ROW = 6
local BAY_SPACING = 15
local BAY_SIZE = { width = 10, length = 19, height = 0.3 }
local ROW_Z = 23

local HALF_WIDTH = 62
local HALF_DEPTH = 46
local HEIGHT = 22
local SHELL = 2

-- Fittings stay beyond these limits, which the guards enforce.
local FITTING_DEPTH = 4
local END_FITTING_DEPTH = 1
local LAMP_HEIGHT = 17.5

-- The two roller doors in the east wall, which stand open onto the test track.
local DOOR = { width = 12, height = 9.6, offset = 7.4 }

local HEX_RADIUS = 2.5

local FLOOR: Kit.Style = { color = "#82888F", material = "SmoothPlastic", reflectance = 0.05 }
local AISLE: Kit.Style = { color = "#4A4F56", material = "SmoothPlastic", reflectance = 0.07 }
local JOINT: Kit.Style = { color = "#4B5057" }
local PAINT: Kit.Style = { color = "#E9EDF1" }
local CHARCOAL: Kit.Style = { color = "#2C3036" }
local DARK: Kit.Style = { color = "#1A1D21" }
local WHITE: Kit.Style = { color = "#DDE1E5" }
local STEEL: Kit.Style = { color = "#4C525A", material = "Metal" }
local ALUMINIUM: Kit.Style = { color = "#B4BAC1", material = "Metal" }
-- Light enough that carbon parts still stand out against it.
local BAY: Kit.Style = { color = "#3A4048", material = "SmoothPlastic", reflectance = 0.1 }
local RUBBER: Kit.Style = { color = "#17181A" }
local TOOL_CYAN: Kit.Style = { color = "#1E93B2" }
local ACCENT: Kit.Style = { color = "#28B9DC", material = "Neon" }
local LAMP: Kit.Style = { color = "#F4F8FF", material = "Neon" }
local WARM_LAMP: Kit.Style = { color = "#FFCB8A", material = "Neon" }

local DAYLIGHT = Color3.fromRGB(255, 248, 238)
local COOL = Color3.fromRGB(214, 234, 255)

local function makeDecor(part: any, parent: any): any
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function decor(
	parent: any,
	name: string,
	x: Kit.Range,
	y: Kit.Range,
	z: Kit.Range,
	style: Kit.Style
): any
	return makeDecor(Kit.block(name, x, y, z, style), parent)
end

local function cylinder(
	parent: any,
	name: string,
	length: number,
	diameter: number,
	cframe: any,
	style: Kit.Style
)
	local part = Kit.wheelCylinder(name, length, diameter, Vector3.zero, style)
	part.CFrame = cframe
	makeDecor(part, parent)
end

local function around(middle: number, size: number): Kit.Range
	return { middle - size / 2, middle + size / 2 }
end

-- Z extents of something standing `near` to `far` studs out from the wall behind a row.
local function fromWall(rowSign: number, near: number, far: number): Kit.Range
	local a, b = rowSign * (HALF_DEPTH - near), rowSign * (HALF_DEPTH - far)
	return { math.min(a, b), math.max(a, b) }
end

local function addLabel(
	part: any,
	face: any,
	text: string,
	options: { pixelsPerStud: number, width: number, height: number, glow: number? }
)
	local gui: any = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = options.pixelsPerStud
	gui.LightInfluence = if options.glow then 0 else 1
	gui.Brightness = options.glow or 1
	gui.Parent = part

	local label: any = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(options.width, options.height)
	label.Position = UDim2.fromScale((1 - options.width) / 2, (1 - options.height) / 2)
	label.Text = text
	label.TextColor3 = Color3.fromRGB(240, 244, 248)
	label.TextScaled = true
	label.FontFace = roblox.Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.Bold,
		Enum.FontStyle.Normal
	)
	label.Parent = gui
end

-- An invisible panel that shines from one face. Shadows stay off for phones.
local function addLight(
	parent: any,
	name: string,
	x: Kit.Range,
	y: Kit.Range,
	z: Kit.Range,
	options: {
		face: any,
		color: any,
		brightness: number,
		range: number,
		angle: number,
	}
)
	local emitter = decor(parent, name, x, y, z, { color = "#FFFFFF", transparency = 1 })
	local light: any = Instance.new("SurfaceLight")
	light.Face = options.face
	light.Angle = options.angle
	light.Range = options.range
	light.Brightness = options.brightness
	light.Color = options.color
	light.Shadows = false
	light.Parent = emitter
end

-- Four joined hexagons of light tubes. Edges that two hexagons share are made once.
local function addHexLamp(parent: any, name: string, x: number, z: number)
	local halfStep = HEX_RADIUS * math.sqrt(3) / 2
	local seen: { [string]: boolean } = {}
	for _, offset in
		{
			{ 0, -1.5 * HEX_RADIUS },
			{ -halfStep, 0 },
			{ halfStep, 0 },
			{ 0, 1.5 * HEX_RADIUS },
		}
	do
		for side = 0, 5 do
			local angle = math.rad(side * 60)
			local edgeX = offset[1] + math.cos(angle) * halfStep
			local edgeZ = offset[2] + math.sin(angle) * halfStep
			local key = string.format("%d,%d", math.round(edgeX * 10), math.round(edgeZ * 10))
			if seen[key] then
				continue
			end
			seen[key] = true
			local tube = decor(
				parent,
				name,
				around(0, 0.24),
				around(0, 0.16),
				around(0, HEX_RADIUS - 0.12),
				LAMP
			)
			tube.CFrame = CFrame.new(x + edgeX, LAMP_HEIGHT + 0.1, z + edgeZ)
				* CFrame.Angles(0, -angle, 0)
		end
	end
end

local function addBay(index: number, x: number, rowSign: number, bays: any, lamps: any, trim: any)
	local z = ROW_Z * rowSign
	local halfWidth, halfLength = BAY_SIZE.width / 2, BAY_SIZE.length / 2
	local bayX, bayZ = { x - halfWidth, x + halfWidth }, { z - halfLength, z + halfLength }
	local name = string.format("Bay%02d", index)

	local pad = Kit.block(name, bayX, { 0, BAY_SIZE.height }, bayZ, BAY)
	if rowSign < 0 then
		pad.CFrame = pad.CFrame * CFrame.Angles(0, math.pi, 0)
	end
	pad.Parent = bays

	local front = z - rowSign * (halfLength + 0.08)
	local glowY = { 0, BAY_SIZE.height - 0.06 }
	decor(
		trim,
		`{name}Glow`,
		{ bayX[1] - 0.16, bayX[2] + 0.16 },
		glowY,
		around(front, 0.16),
		ACCENT
	)
	for _, side in { -1, 1 } do
		decor(trim, `{name}Glow`, around(x + side * (halfWidth + 0.08), 0.16), glowY, bayZ, ACCENT)
	end

	local plate =
		decor(trim, `{name}Number`, around(x, 3), { 0, 0.06 }, around(front - rowSign, 1.3), DARK)
	if rowSign > 0 then
		-- Turned so the number reads upright to someone in the aisle looking at the car.
		plate.CFrame = plate.CFrame * CFrame.Angles(0, math.pi, 0)
	end
	addLabel(
		plate,
		Enum.NormalId.Top,
		string.format("%02d", index),
		{ pixelsPerStud = 40, width = 0.9, height = 0.9 }
	)

	addHexLamp(lamps, `{name}Lamp`, x, z)
	addLight(lamps, `{name}Light`, around(x, 9), around(LAMP_HEIGHT, 0.2), around(z, 15), {
		face = Enum.NormalId.Bottom,
		color = DAYLIGHT,
		brightness = 0.8,
		range = 28,
		angle = 120,
	})
end

-- An end wall `depth` from the middle of the room, with openings for both doors.
local function wallWithDoors(
	parent: any,
	name: string,
	x: Kit.Range,
	depth: number,
	style: Kit.Style
): { any }
	local inner, outer = DOOR.offset - DOOR.width / 2, DOOR.offset + DOOR.width / 2
	local parts = { Kit.block(name, x, { DOOR.height, HEIGHT }, { -outer, outer }, style) }
	for _, z in { { -depth, -outer }, { -inner, inner }, { outer, depth } } do
		table.insert(parts, Kit.block(name, x, { 0, HEIGHT }, z, style))
	end
	-- The middle piece would overlap the one above the doors.
	parts[3].Size = Vector3.new(x[2] - x[1], DOOR.height, inner * 2)
	parts[3].CFrame = CFrame.new((x[1] + x[2]) / 2, DOOR.height / 2, 0)
	for _, part in parts do
		part.Parent = parent
	end
	return parts
end

local function addShell(structure: any)
	local x, z = { -HALF_WIDTH, HALF_WIDTH }, { -HALF_DEPTH, HALF_DEPTH }
	local outerX = { -HALF_WIDTH - SHELL, HALF_WIDTH + SHELL }
	local outerZ = { -HALF_DEPTH - SHELL, HALF_DEPTH + SHELL }
	local wallY = { 0, HEIGHT }
	for _, part in
		{
			Kit.block("Floor", outerX, { -1, 0 }, outerZ, FLOOR),
			Kit.block("Ceiling", outerX, { HEIGHT, HEIGHT + SHELL }, outerZ, DARK),
			Kit.block("NorthWall", outerX, wallY, { outerZ[1], z[1] }, CHARCOAL),
			Kit.block("SouthWall", outerX, wallY, { z[2], outerZ[2] }, CHARCOAL),
			Kit.block("WestWall", { outerX[1], x[1] }, wallY, z, CHARCOAL),
		}
	do
		part.Parent = structure
	end
	wallWithDoors(structure, "EastWall", { x[2], outerX[2] }, HALF_DEPTH, CHARCOAL)
end

local function addGuards(guards: any)
	local x, z = HALF_WIDTH - END_FITTING_DEPTH, HALF_DEPTH - FITTING_DEPTH
	local y = { 0, HEIGHT }
	local style: Kit.Style = { color = "#FFFFFF", transparency = 1 }
	local walls = {
		Kit.block("NorthGuard", { -HALF_WIDTH, HALF_WIDTH }, y, { -z - 0.2, -z }, style),
		Kit.block("SouthGuard", { -HALF_WIDTH, HALF_WIDTH }, y, { z, z + 0.2 }, style),
		Kit.block("WestGuard", { -x - 0.2, -x }, y, { -z, z }, style),
	}
	for _, part in walls do
		part.CastShadow = false
		part.Parent = guards
	end
	for _, part in wallWithDoors(guards, "EastGuard", { x, x + 0.2 }, z, style) do
		part.CastShadow = false
	end
	local ceiling = Kit.block(
		"CeilingGuard",
		{ -HALF_WIDTH, HALF_WIDTH },
		{ LAMP_HEIGHT - 0.3, LAMP_HEIGHT - 0.1 },
		{ -HALF_DEPTH, HALF_DEPTH },
		style
	)
	ceiling.CanCollide = false
	ceiling.CastShadow = false
	ceiling.Parent = guards
end

local function addFloorMarkings(trim: any)
	local aisle = ROW_Z - BAY_SIZE.length / 2 - 3
	local x = { -HALF_WIDTH, HALF_WIDTH }
	decor(trim, "Aisle", x, { 0, 0.03 }, { -aisle, aisle }, AISLE)
	for _, rowSign in { 1, -1 } do
		decor(trim, "AisleLine", x, { 0, 0.05 }, around(rowSign * aisle, 0.3), PAINT)
		decor(
			trim,
			"FloorJoint",
			x,
			{ 0, 0.02 },
			around(rowSign * (ROW_Z + BAY_SIZE.length / 2 + 2), 0.12),
			JOINT
		)
		for line = 0, BAYS_PER_ROW do
			decor(
				trim,
				"BayLine",
				around((line - BAYS_PER_ROW / 2) * BAY_SPACING, 0.3),
				{ 0, 0.04 },
				around(rowSign * ROW_Z, BAY_SIZE.length),
				PAINT
			)
		end
	end
end

local function addCeiling(fittings: any, lamps: any)
	for line = -4, 4 do
		local x = line * BAY_SPACING
		local z = { -HALF_DEPTH, HALF_DEPTH }
		decor(fittings, "BeamWeb", around(x, 0.3), { 19.8, HEIGHT }, z, STEEL)
		decor(fittings, "BeamFlange", around(x, 1.3), { 19.5, 19.8 }, z, STEEL)
	end
	for _, z in { -36, -18, 18, 36 } do
		decor(
			fittings,
			"Purlin",
			{ -HALF_WIDTH, HALF_WIDTH },
			{ 20.6, 21.2 },
			around(z, 0.5),
			STEEL
		)
	end
	for _, side in { -1, 1 } do
		cylinder(fittings, "Duct", HALF_WIDTH * 2, 1.8, CFrame.new(0, 18.5, side * 9.5), ALUMINIUM)
		for ring = -1, 1 do
			cylinder(
				fittings,
				"DuctRing",
				0.4,
				2,
				CFrame.new(ring * BAY_SPACING * 2 + BAY_SPACING / 2, 18.5, side * 9.5),
				STEEL
			)
		end
		decor(
			lamps,
			"AisleLamp",
			{ -52, 52 },
			around(LAMP_HEIGHT + 0.1, 0.2),
			around(side * 4, 0.35),
			LAMP
		)
		addLight(
			lamps,
			"AisleLight",
			around(side * 28, 50),
			around(LAMP_HEIGHT, 0.2),
			around(0, 8),
			{
				face = Enum.NormalId.Bottom,
				color = COOL,
				brightness = 0.55,
				range = 26,
				angle = 120,
			}
		)
	end
	decor(lamps, "AisleGlow", { -52, 52 }, around(LAMP_HEIGHT + 0.1, 0.16), around(0, 0.2), ACCENT)
end

local function addWorkbench(parent: any, x: number, rowSign: number)
	local function z(near: number, far: number): Kit.Range
		return fromWall(rowSign, near, far)
	end
	decor(parent, "BenchBody", around(x, 11), { 0.3, 3 }, z(0.5, 3.2), CHARCOAL)
	decor(parent, "BenchTop", around(x, 11.4), { 3, 3.25 }, z(0.4, 3.5), ALUMINIUM)
	for _, side in { -1, 1 } do
		decor(parent, "BenchDoor", around(x + side * 2.7, 5.1), { 0.6, 2.8 }, z(3.2, 3.3), STEEL)
	end
	decor(parent, "ToolBoard", around(x, 10.4), { 4, 7.6 }, z(0.4, 0.6), DARK)
	for tool = 1, 5 do
		local length = 1.2 + (tool * 5 % 7) * 0.2
		local style = if tool % 3 == 0 then TOOL_CYAN else ALUMINIUM
		decor(
			parent,
			"Tool",
			around(x - 5.4 + tool * 1.8, 0.36),
			{ 7 - length, 7 },
			z(0.6, 0.75),
			style
		)
	end
	decor(parent, "WallCabinet", around(x, 11), { 8, 10.2 }, z(0.4, 2.2), WHITE)
	decor(parent, "WallCabinetLight", around(x, 10.4), { 7.9, 8 }, z(1.4, 1.7), WARM_LAMP)
end

local function addToolChests(parent: any, x: number, rowSign: number)
	local function z(near: number, far: number): Kit.Range
		return fromWall(rowSign, near, far)
	end
	for _, chest in { { offset = -3.1, style = TOOL_CYAN }, { offset = 3.1, style = WHITE } } do
		local middle = x + chest.offset
		decor(parent, "ChestBase", around(middle, 5.6), { 0, 0.4 }, z(0.6, 3), DARK)
		decor(parent, "Chest", around(middle, 5.8), { 0.4, 4.6 }, z(0.5, 3.2), chest.style)
		decor(parent, "ChestTop", around(middle, 6), { 4.6, 4.8 }, z(0.4, 3.3), DARK)
		for drawer = 0, 2 do
			decor(
				parent,
				"DrawerPull",
				around(middle, 5),
				{ 1.5 + drawer * 1.05, 1.64 + drawer * 1.05 },
				z(3.2, 3.32),
				DARK
			)
		end
	end
	decor(parent, "Screen", around(x, 7), { 6, 9.8 }, z(0.4, 0.7), DARK)
	decor(parent, "ScreenGlow", around(x, 6.4), { 6.3, 6.45 }, z(0.7, 0.75), ACCENT)
	for bar = 0, 3 do
		decor(
			parent,
			"ScreenBar",
			around(x - 2.25 + bar * 1.5, 0.9),
			{ 6.7, 7.4 + (bar * 3 % 5) * 0.45 },
			z(0.7, 0.75),
			TOOL_CYAN
		)
	end
end

local function addTireRack(parent: any, x: number, rowSign: number)
	local function z(near: number, far: number): Kit.Range
		return fromWall(rowSign, near, far)
	end
	for _, side in { -1, 1 } do
		decor(
			parent,
			"RackPost",
			around(x + side * 5.6, 0.3),
			{ 0, 8.2 },
			around(rowSign * (HALF_DEPTH - 1.9), 1.2),
			STEEL
		)
	end
	local toAisle = CFrame.Angles(0, math.pi / 2, 0)
	for shelf = 0, 1 do
		local bottom = 0.8 + shelf * 4
		decor(parent, "RackShelf", around(x, 11), { bottom - 0.2, bottom }, z(1, 2.8), STEEL)
		for tire = 0, 3 do
			local position = Vector3.new(x - 4 + tire * 2.67, bottom + 1.45, 0)
			local depth = rowSign * (HALF_DEPTH - 1.9)
			cylinder(
				parent,
				"Tire",
				1.5,
				2.9,
				CFrame.new(position.X, position.Y, depth) * toAisle,
				RUBBER
			)
			cylinder(
				parent,
				"Rim",
				1.6,
				1.9,
				CFrame.new(position.X, position.Y, depth) * toAisle,
				if shelf == 1 then STEEL else ALUMINIUM
			)
		end
	end
end

-- A two-post lift parked against the wall, with its arms folded in.
local function addLift(parent: any, x: number, rowSign: number)
	local function z(near: number, far: number): Kit.Range
		return fromWall(rowSign, near, far)
	end
	for _, side in { -1, 1 } do
		local post = x + side * 5
		decor(parent, "LiftPost", around(post, 1.3), { 0, 12 }, z(1, 2.4), STEEL)
		decor(parent, "LiftCarriage", around(post, 1.6), { 1, 3.4 }, z(0.9, 2.7), TOOL_CYAN)
		decor(parent, "LiftArm", around(post - side * 2.2, 4), { 1.2, 1.7 }, z(2, 2.6), ALUMINIUM)
	end
	decor(parent, "LiftBeam", around(x, 11.3), { 12, 12.6 }, z(1.2, 2.2), STEEL)
end

local WALL_FITTINGS = { addWorkbench, addTireRack, addToolChests }

local function addBackWall(rowSign: number, structure: any, fittings: any, trim: any)
	local function z(near: number, far: number): Kit.Range
		return fromWall(rowSign, near, far)
	end
	for line = -4, 4 do
		local x = line * BAY_SPACING
		decor(structure, "Column", around(x, 1.2), { 0, HEIGHT }, z(0, 1), STEEL)
		decor(structure, "ColumnGlow", around(x, 0.16), { 1, 12.6 }, z(1, 1.06), ACCENT)
	end
	for module = 1, 8 do
		local x = (module - 4.5) * BAY_SPACING
		decor(structure, "WallPanel", around(x, 13.2), { 0.8, 12.6 }, z(0, 0.35), WHITE)
		if module == 1 or module == 8 then
			addLift(fittings, x, rowSign)
		else
			-- Opposite bays get different fittings behind them.
			local kind = (module + rowSign) % #WALL_FITTINGS + 1
			WALL_FITTINGS[kind](fittings, x, rowSign)
		end
	end
	local x = { -HALF_WIDTH, HALF_WIDTH }
	decor(structure, "PanelSeam", x, { 7.2, 7.4 }, z(0, 0.37), DARK)
	decor(structure, "WallCap", x, { 12.8, 13.3 }, z(0, 0.9), DARK)
	decor(trim, "WallGlow", x, { 13.3, 13.45 }, z(0.3, 0.7), LAMP)
end

local function addRollerDoor(parent: any, trim: any, z: number)
	local wall = HALF_WIDTH
	local width, height = DOOR.width, DOOR.height
	-- Rolled up above the opening.
	local roll = CFrame.new(wall - 1, height + 1, z) * CFrame.Angles(0, math.pi / 2, 0)
	cylinder(parent, "RollerDoor", width, 1.6, roll, ALUMINIUM)
	for _, side in { -1, 1 } do
		local jamb = z + side * (width / 2 + 0.4)
		decor(
			parent,
			"DoorJamb",
			{ wall - 0.8, wall },
			{ 0, height + 0.8 },
			around(jamb, 0.8),
			DARK
		)
		decor(
			trim,
			"DoorGlow",
			{ wall - 0.86, wall - 0.8 },
			{ 0.4, height + 0.4 },
			around(jamb, 0.16),
			ACCENT
		)
	end
	decor(
		parent,
		"DoorHead",
		{ wall - 0.8, wall },
		{ height, height + 0.8 },
		around(z, width),
		DARK
	)
end

-- The wall the spawn looks at: two roller doors under a backlit sign.
local function addEastWall(structure: any, trim: any, lamps: any)
	local wall = HALF_WIDTH
	for _, side in { -1, 1 } do
		addRollerDoor(structure, trim, side * DOOR.offset)
		for panel = 0, 2 do
			local z = side * (19.2 + panel * 9)
			decor(
				structure,
				"EndPanel",
				{ wall - 0.35, wall },
				{ 0.8, 12.6 },
				around(z, 8.6),
				WHITE
			)
		end
		decor(
			structure,
			"EndCap",
			{ wall - 0.8, wall },
			{ 12.8, 13.3 },
			around(side * 30, 31),
			DARK
		)
	end
	decor(trim, "SignHalo", { wall - 0.4, wall - 0.2 }, { 11.5, 16.5 }, around(0, 34.4), ACCENT)
	local board = decor(
		structure,
		"Sign",
		{ wall - 0.9, wall - 0.4 },
		{ 11.7, 16.3 },
		around(0, 34),
		DARK
	)
	addLabel(
		board,
		Enum.NormalId.Left,
		"AUTOMOTIVE SHOWDOWN",
		{ pixelsPerStud = 30, width = 0.92, height = 0.6, glow = 1.6 }
	)
	addLight(lamps, "EntranceLight", around(wall - 10, 0.2), { 14, 17 }, around(0, 40), {
		face = Enum.NormalId.Right,
		color = COOL,
		brightness = 0.45,
		range = 20,
		angle = 120,
	})
end

local function addWestWall(structure: any, trim: any)
	local wall = -HALF_WIDTH
	for panel = -4, 4 do
		local style = if panel % 2 == 0 then WHITE else CHARCOAL
		decor(
			structure,
			"EndPanel",
			{ wall, wall + 0.35 },
			{ 0.8, 12.6 },
			around(panel * 9, 8.6),
			style
		)
	end
	local z = { -HALF_DEPTH + FITTING_DEPTH, HALF_DEPTH - FITTING_DEPTH }
	decor(structure, "EndCap", { wall, wall + 0.8 }, { 12.8, 13.3 }, z, DARK)
	decor(trim, "WallGlow", { wall + 0.2, wall + 0.6 }, { 13.3, 13.45 }, z, LAMP)
end

local function build(): any
	local garage: any = Instance.new("Model")
	garage.Name = "Garage"

	local structure = Kit.folder("Structure", garage)
	local fittings = Kit.folder("Fittings", garage)
	local trim = Kit.folder("Trim", garage)
	local lamps = Kit.folder("Lamps", garage)
	local bays = Kit.folder("Bays", garage)

	addShell(structure)
	addGuards(Kit.folder("Guards", garage))
	addFloorMarkings(trim)
	addCeiling(fittings, lamps)
	for _, rowSign in { 1, -1 } do
		addBackWall(rowSign, structure, fittings, trim)
	end
	addEastWall(structure, trim, lamps)
	addWestWall(structure, trim)

	-- Bays are numbered outward from the player spawn at the west end.
	local index = 0
	for column = 1, BAYS_PER_ROW do
		local bayX = (column - (BAYS_PER_ROW + 1) / 2) * BAY_SPACING
		for _, rowSign in { 1, -1 } do
			index += 1
			addBay(index, bayX, rowSign, bays, lamps, trim)
		end
	end

	local spawn: any = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(10, 0.2, 10)
	-- Turned to look along the aisle, toward the sign on the east wall.
	spawn.CFrame = CFrame.new(-48, 0.1, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	spawn.Color = Color3.fromHex(AISLE.color)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Reflectance = AISLE.reflectance
	spawn.Neutral = true
	spawn.Parent = garage
	for _, side in { -1, 1 } do
		decor(trim, "SpawnGlow", around(-48, 10.3), { 0, 0.14 }, around(side * 5.08, 0.15), ACCENT)
		decor(
			trim,
			"SpawnGlow",
			around(-48 + side * 5.08, 0.15),
			{ 0, 0.14 },
			around(0, 10),
			ACCENT
		)
	end

	for _, descendant in garage:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
	return garage
end

return build
