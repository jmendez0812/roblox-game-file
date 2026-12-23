--[[
	The lobby showroom: a compact, dark automotive showroom where players arrive and the main menu
	is shown over the featured car.

	Areas, as seen from the spawn looking north (-Z):
	- centre: the display platform, its light ring, spotlights and CarMount (LobbyService puts the
	  featured car on it).
	- north: the SHOWDOWN ARENA entrance, with a matchmaking terminal on each side.
	- east: the MY GARAGE door, which takes players to the motorsport garage.
	- west: the rankings wall.
	- south: the lounge, where players arrive and gather.

	Everything is built around its own origin and then moved to ORIGIN, far from the garage, so the
	garage streams out while players are here. The model is persistent, so its prompts, camera
	marks and car are always on every client.

	Markers the game code reads: Spawn, Bounds, CarMount, MenuCamera, terminal screens tagged
	ShowdownTerminal, and prompts with a LobbyAction attribute ("Matchmaking" or "Garage").
]]

local roblox = require("@lune/roblox")

local Kit = require("./ModelKit")

local CFrame, Color3, Enum, Instance, Vector3 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.Vector3

-- Far west of the garage (x -293 to 63) and the track (x 64 to 1135), beyond streaming range.
local ORIGIN = CFrame.new(-1400, 0, 0)

-- Inside faces of the walls, in studs from the origin.
local HALF_WIDTH = 60
local NORTH, SOUTH = -45, 45
local HEIGHT = 32
local WALL = 1.2

local ARENA_HALF_WIDTH, ARENA_HEIGHT, ARENA_DEPTH = 14, 18, 18
local GARAGE_HALF_WIDTH, GARAGE_HEIGHT = 12, 16
local PLATFORM_Z = -6

local ACCENT_HEX = "#147CCE"

-- Dark grey, not black: the room still reads as dark industrial, but its walls catch the light.
local FLOOR: Kit.Style = { color = "#414751", material = "Marble", reflectance = 0.11 }
local WALLS: Kit.Style = { color = "#353A41", material = "Concrete" }
local PANEL: Kit.Style = { color = "#202832", material = "SmoothPlastic" }
local STEEL: Kit.Style = { color = "#101215", material = "Metal" }
local PLATE: Kit.Style = { color = "#39404B", material = "Metal", reflectance = 0.12 }
local GLASS: Kit.Style = { color = "#8FB3CC", material = "Glass", transparency = 0.72 }
local DARK_GLASS: Kit.Style = { color = "#0D1116", material = "Glass", transparency = 0.25 }
local FABRIC: Kit.Style = { color = "#2A2F36", material = "Fabric" }
local ACCENT: Kit.Style = { color = ACCENT_HEX, material = "Neon" }
local WHITE_LIGHT: Kit.Style = { color = "#EAF4FF", material = "Neon" }
local OUTSIDE: Kit.Style = { color = "#2E3136", material = "Asphalt" }

local function anchor(part: any, parent: any): any
	part.Anchored = true
	part.Parent = parent
	return part
end

local function solid(
	name: string,
	x: Kit.Range,
	y: Kit.Range,
	z: Kit.Range,
	style: Kit.Style,
	parent: any
): any
	return anchor(Kit.block(name, x, y, z, style), parent)
end

-- Lights, strips and glass that nothing should bump into, stand on, or block the camera with.
local function trim(
	name: string,
	x: Kit.Range,
	y: Kit.Range,
	z: Kit.Range,
	style: Kit.Style,
	parent: any
): any
	local part = solid(name, x, y, z, style, parent)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- An invisible marker that takes part in nothing.
local function marker(className: string, name: string, size: any, frame: any, parent: any): any
	local part: any = Instance.new(className :: any)
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return anchor(part, parent)
end

-- A flat disc of `diameter`, from `bottom` to `top`.
local function disc(
	name: string,
	diameter: number,
	bottom: number,
	top: number,
	at: any,
	style: Kit.Style,
	parent: any
): any
	local part: any = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(top - bottom, diameter, diameter)
	part.CFrame = CFrame.new(at.X, (top + bottom) / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	Kit.applyStyle(part, style)
	return anchor(part, parent)
end

local function light(className: string, parent: any, properties: { [string]: any }): any
	local item: any = Instance.new(className :: any)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end

-- Text on one face of a part. `lines` are { text, size in pixels, colour, bold }.
local function signText(part: any, face: string, lines: { { any } }, gap: number?)
	local gui: any = Instance.new("SurfaceGui")
	gui.Name = "Text"
	gui.Face = (Enum.NormalId :: any)[face]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.Parent = part

	local column: any = Instance.new("Frame")
	column.Name = "Column"
	column.BackgroundTransparency = 1
	column.Size = roblox.UDim2.fromScale(1, 1)
	column.Parent = gui
	local layout: any = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = roblox.UDim.new(0, gap or 8)
	layout.Parent = column

	for index, line in lines do
		local label: any = Instance.new("TextLabel")
		label.Name = `Line{index}`
		label.LayoutOrder = index
		label.BackgroundTransparency = 1
		label.Size = roblox.UDim2.new(0.92, 0, 0, line[2])
		label.Text = line[1]
		label.TextSize = line[2]
		label.TextColor3 = Color3.fromHex(line[3])
		label.FontFace =
			roblox.Font.fromEnum(if line[4] then Enum.Font.GothamBlack else Enum.Font.GothamMedium)
		label.TextWrapped = true
		label.Parent = column
	end
end

local function prompt(parent: any, action: string, actionText: string, objectText: string)
	local item: any = Instance.new("ProximityPrompt")
	item.Name = "Prompt"
	item.ActionText = actionText
	item.ObjectText = objectText
	item.HoldDuration = 0
	item.MaxActivationDistance = 10
	item.RequiresLineOfSight = false
	item:SetAttribute("LobbyAction", action)
	item.Parent = parent
end

local function addShell(model: any)
	local shell = Kit.folder("Shell", model)
	local outerWest, outerEast = -HALF_WIDTH - WALL, HALF_WIDTH + WALL
	local arenaBack = NORTH - ARENA_DEPTH

	solid("Outside", { -120, 120 }, { -1.4, -0.2 }, { -110, 110 }, OUTSIDE, shell)
	solid(
		"Floor",
		{ outerWest, outerEast },
		{ -1, 0 },
		{ arenaBack - WALL, SOUTH + WALL },
		FLOOR,
		shell
	)
	solid(
		"Roof",
		{ outerWest, outerEast },
		{ HEIGHT, HEIGHT + 1 },
		{ NORTH - WALL, SOUTH + WALL },
		WALLS,
		shell
	)

	-- The observation gallery has a full-height curtain wall.
	solid("WallSouth", { outerWest, outerEast }, { 0, 3 }, { SOUTH, SOUTH + WALL }, WALLS, shell)
	solid(
		"Glazing",
		{ outerWest, outerEast },
		{ 3, HEIGHT },
		{ SOUTH, SOUTH + 0.2 },
		{ material = "Glass", color = "#779CBF", transparency = 0.83 },
		shell
	)
	solid(
		"WallWest",
		{ outerWest, -HALF_WIDTH },
		{ 0, HEIGHT },
		{ NORTH - WALL, SOUTH },
		WALLS,
		shell
	)

	-- North wall, open for the arena.
	local north = { NORTH - WALL, NORTH }
	solid("WallNorth", { outerWest, -ARENA_HALF_WIDTH }, { 0, HEIGHT }, north, WALLS, shell)
	solid("WallNorth", { ARENA_HALF_WIDTH, outerEast }, { 0, HEIGHT }, north, WALLS, shell)
	solid(
		"WallNorth",
		{ -ARENA_HALF_WIDTH, ARENA_HALF_WIDTH },
		{ ARENA_HEIGHT, HEIGHT },
		north,
		WALLS,
		shell
	)

	-- East wall, open for the garage door.
	local east = { HALF_WIDTH, outerEast }
	solid("WallEast", east, { 0, HEIGHT }, { NORTH - WALL, -GARAGE_HALF_WIDTH }, WALLS, shell)
	solid("WallEast", east, { 0, HEIGHT }, { GARAGE_HALF_WIDTH, SOUTH }, WALLS, shell)
	solid(
		"WallEast",
		east,
		{ GARAGE_HEIGHT, HEIGHT },
		{ -GARAGE_HALF_WIDTH, GARAGE_HALF_WIDTH },
		WALLS,
		shell
	)

	-- Steel columns along the walls, and beams across the ceiling.
	for _, x in { -HALF_WIDTH + 1, HALF_WIDTH - 1 } do
		for _, z in { NORTH + 1, -15, 15, SOUTH - 1 } do
			if not (x > 0 and math.abs(z) < GARAGE_HALF_WIDTH + 2) then
				solid("Column", { x - 1, x + 1 }, { 0, HEIGHT }, { z - 1, z + 1 }, STEEL, shell)
			end
		end
	end
	for _, z in { -30, 0, 30 } do
		trim(
			"Beam",
			{ -HALF_WIDTH, HALF_WIDTH },
			{ HEIGHT - 2.2, HEIGHT },
			{ z - 0.8, z + 0.8 },
			STEEL,
			shell
		)
	end
	-- A thin blue line where the walls meet the floor, as in the reference showrooms.
	trim(
		"Skirting",
		{ -HALF_WIDTH, -HALF_WIDTH + 0.2 },
		{ 0.3, 0.5 },
		{ NORTH, SOUTH },
		ACCENT,
		shell
	)
	trim(
		"Skirting",
		{ -HALF_WIDTH, HALF_WIDTH },
		{ 0.3, 0.5 },
		{ SOUTH - 0.2, SOUTH },
		ACCENT,
		shell
	)

	marker(
		"Part",
		"Bounds",
		Vector3.new(outerEast - outerWest, HEIGHT + 6, SOUTH - arenaBack + 2 * WALL),
		CFrame.new(0, HEIGHT / 2, (SOUTH + arenaBack) / 2),
		model
	)
end

-- A ring of six light bars on the ceiling, with one light for the whole ring.
local function hexRing(name: string, x: number, z: number, radius: number, parent: any)
	local ring: any = Instance.new("Model")
	ring.Name = name
	ring.Parent = parent
	local y = HEIGHT - 3.2
	local length = radius + 0.3
	for side = 0, 5 do
		local angle = math.rad(60 * side)
		local bar = trim(
			"Bar",
			{ -length / 2, length / 2 },
			{ -0.25, 0.25 },
			{ -0.25, 0.25 },
			WHITE_LIGHT,
			ring
		)
		local mid = radius * math.cos(math.rad(30))
		bar.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, mid)
	end
	local center = marker("Part", "Light", Vector3.new(1, 1, 1), CFrame.new(x, y - 1, z), ring)
	light(
		"PointLight",
		center,
		{ Range = 55, Brightness = 0.86, Color = Color3.fromHex("#FFF7EE"), Shadows = true }
	)
end

-- A low-detail city beyond the glazed wall. A deterministic pattern keeps
-- the skyline identical in every build without loading external textures.
local function gallery(model: any)
	local room = Kit.folder("Gallery", model)
	local violet = { color = "#8846CB", material = "Neon" }
	local ice = { color = "#5794B1", material = "Neon" }
	local metal = { color = "#47515E", material = "Metal", reflectance = 0.15 }
	local function bar(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		style: Kit.Style
	)
		return trim(
			name,
			{ x - w / 2, x + w / 2 },
			{ y - h / 2, y + h / 2 },
			{ z - d / 2, z + d / 2 },
			style,
			room
		)
	end
	for i = -5, 5 do
		local x = i * 11
		bar("Mullion", x, 17, 44.5, 0.48, 30, 1.1, STEEL)
		bar("Cap", x, 17, 43.92, 0.24, 30, 0.15, metal)
	end
	for _, y in { 3, 18, 29 } do
		bar("Transom", 0, y, 44.4, 120, 0.42, 1.2, STEEL)
	end
	bar("Sill", 0, 3.24, 43.9, 120, 0.13, 0.24, ACCENT)
	-- Dark horizon and layered buildings with intermittent bands of office lights.
	bar("Horizon", 0, 30, 109, 280, 115, 2, { color = "#323D4A", material = "Neon" })
	local palette = {
		{ color = "#40505E", material = "Neon" },
		{ color = "#71634F", material = "Neon" },
		{ color = "#495970", material = "Neon" },
	}
	for i = -11, 11 do
		local x = i * 10.5
		local z = if i % 2 == 0 then 74 else 92
		local top = 8 + ((i * 71 + i * i * 13 + 4) % 26)
		local width = 8 + (i * 17) % 6
		bar(
			"Tower",
			x,
			(top - 14) / 2,
			z,
			width,
			top + 14,
			7,
			{ color = if i % 2 == 0 then "#121C32" else "#1E2C47", material = "Neon" }
		)
		bar(
			"Crown",
			x,
			top + 0.75,
			z,
			width * 0.63,
			1.5,
			5,
			{ color = "#18213B", material = "Neon" }
		)
		if i % 3 == 0 then
			bar("Beacon", x, top + 3, z, 0.19, 4, 0.19, metal)
			bar(
				"Warning",
				x,
				top + 5,
				z,
				0.38,
				0.36,
				0.38,
				{ color = "#FD3446", material = "Neon" }
			)
			bar(
				"Roofline",
				x,
				top - 0.12,
				z - 3.55,
				width,
				0.19,
				0.12,
				if i > 0 then violet else ACCENT
			)
		end
		for row = 1, math.floor((top + 4) / 1.45) do
			local pattern = (row * 17 + i * 41 + row * i) % 13
			if pattern < 4 then
				continue
			end
			local length = width * (0.05 + pattern * 0.017)
			local dx = (width - length) * ((pattern % 5) - 2) * 0.21
			bar(
				"Office",
				x + dx,
				top - row * 1.45,
				z - 3.55,
				length,
				0.42,
				0.12,
				palette[1 + pattern % 3]
			)
		end
	end
	for _, side in { -1, 1 } do
		local color = if side < 0 then ACCENT else violet
		for i = 0, 5 do
			local z = 12 + i * 4.9
			local x = side * (22 + 0.67 * i)
			bar("Fin", x, 15.8, z, 1.2, 31.6, 2.4, STEEL)
			bar("Reveal", x - side * 0.62, 15.8, z, 0.15, 31.6, 2.1, metal)
			local strip = bar("Blade", x - side * 0.74, 15, z - 1, 0.16, 29.8, 0.24, color)
			if i % 3 == 0 then
				light(
					"PointLight",
					strip,
					{ Color = strip.Color, Range = 21, Brightness = 1.25, Shadows = false }
				)
			end
		end
		for _, z in { -33, -16, 1, 18, 35 } do
			bar("RoofRunner", side * 28, 30, z, 52, 0.28, 0.44, metal)
			bar("RoofLED", side * 28, 29.82, z, 46, 0.08, 0.21, ice)
		end
		for _, z in { -36, -29, -22, 20, 27, 34 } do
			bar("WallBlade", side * 59.5, 14, z, 0.7, 28, 1.5, STEEL)
			bar("WallLED", side * 59.09, 14, z, 0.14, 23, 0.27, color)
		end
		local bank = bar("Softbox", side * 13, 12, PLATFORM_Z, 0.46, 1.1, 17, STEEL)
		bank.CFrame *= CFrame.Angles(0, 0, side * math.rad(40))
		local diffuser = bar("Diffuser", 0, 0, 0, 0.1, 1, 16, ice)
		diffuser.CFrame = bank.CFrame * CFrame.new(-side * 0.25, 0, 0)
		light("SurfaceLight", diffuser, {
			Face = if side < 0 then Enum.NormalId.Right else Enum.NormalId.Left,
			Angle = 100,
			Range = 23,
			Brightness = 0.7,
			Color = Color3.fromHex(if side < 0 then "#9CD4FF" else "#DDCBFF"),
			Shadows = false,
		})
		for _, z in { -14, 2 } do
			bar("Suspension", side * 13, 22, z, 0.08, 19.6, 0.08, STEEL)
		end
	end
	for i = -5, 5 do
		bar("ExpansionJoint", i * 10, 0.007, 0, 0.035, 0.012, 90, STEEL)
	end
	for i = -4, 4 do
		bar("ExpansionJoint", 0, 0.007, i * 10, 120, 0.012, 0.035, STEEL)
	end
end

local function addLights(model: any)
	local lights = Kit.folder("Lights", model)
	hexRing("HexLight", -32, -22, 7, lights)
	hexRing("HexLight", 32, -22, 7, lights)
	hexRing("HexLight", -32, 26, 7, lights)
	hexRing("HexLight", 32, 26, 7, lights)
	hexRing("HexLight", 0, 30, 5, lights)
end

local function addDisplay(model: any)
	local display: any = Instance.new("Model")
	display.Name = "Display"
	display.Parent = model
	local at = Vector3.new(0, 0, PLATFORM_Z)

	disc("Plinth", 32, 0, 0.62, at, { color = "#15181C", material = "Concrete" }, display)
	local ring = disc("LightRing", 29.35, 0.62, 0.76, at, ACCENT, display)
	ring.CanCollide = false
	ring.CastShadow = false
	disc("Turntable", 29, 0.76, 1.6, at, PLATE, display)
	disc(
		"BrushedEdge",
		29.06,
		1.29,
		1.46,
		at,
		{ color = "#787F89", material = "Metal", reflectance = 0.22 },
		display
	)
	disc("Pinstripe", 29.08, 1.08, 1.145, at, ACCENT, display)
	for i = 0, 47 do
		local tick = trim(
			"Index",
			{ -0.036, 0.036 },
			{ 1.601, 1.612 },
			{ 0, if i % 4 == 0 then 0.6 else 0.23 },
			if i % 4 == 0 then ACCENT else { color = "#8198AC", material = "Metal" },
			display
		)
		tick.CFrame = CFrame.new(at)
			* CFrame.Angles(0, math.rad(i * 7.5), 0)
			* CFrame.new(0, 1.606, 13.92)
	end

	marker("Part", "CarMount", Vector3.new(2, 0.2, 2), CFrame.new(0, 1.5, PLATFORM_Z), display)
	-- Keeps players off the turntable, so nobody stands inside the car.
	local barrier =
		disc("Barrier", 28, 1.6, 9, at, { color = "#000000", transparency = 1 }, display)
	barrier.CastShadow = false
	barrier.CanQuery = false

	-- Spotlights on a frame above the car.
	local rigY = { HEIGHT - 6, HEIGHT - 5.4 }
	trim("SpotRig", { -14, 14 }, rigY, { PLATFORM_Z - 0.3, PLATFORM_Z + 0.3 }, STEEL, display)
	trim("SpotRig", { -0.3, 0.3 }, rigY, { PLATFORM_Z - 14, PLATFORM_Z + 14 }, STEEL, display)
	for _, offset in { { -12, 0 }, { 12, 0 }, { 0, -12 }, { 0, 12 } } do
		local lamp = trim(
			"Spot",
			{ offset[1] - 0.7, offset[1] + 0.7 },
			{ HEIGHT - 7.2, HEIGHT - 6 },
			{ PLATFORM_Z + offset[2] - 0.7, PLATFORM_Z + offset[2] + 0.7 },
			STEEL,
			display
		)
		light("SpotLight", lamp, {
			Face = Enum.NormalId.Bottom,
			Angle = 55,
			Range = 34,
			Brightness = 0.54,
			Color = Color3.fromHex("#FFFAF4"),
			Shadows = true,
		})
	end

	-- Where the menu camera looks from. It looks at the car.
	marker(
		"Part",
		"MenuCamera",
		Vector3.new(1, 1, 1),
		CFrame.lookAt(Vector3.new(0, 6.55, PLATFORM_Z - 24), Vector3.new(0, 2.9, PLATFORM_Z)),
		model
	)
end

local function terminal(x: number, parent: any)
	local kiosk: any = Instance.new("Model")
	kiosk.Name = "Terminal"
	kiosk.Parent = parent
	local z = NORTH + 6
	solid("Base", { x - 1.6, x + 1.6 }, { 0, 3.6 }, { z - 1.2, z + 1.2 }, STEEL, kiosk)
	solid("Bezel", { x - 2.2, x + 2.2 }, { 3.6, 7.6 }, { z - 0.5, z + 0.3 }, STEEL, kiosk)
	trim("Glow", { x - 1.7, x + 1.7 }, { 0.1, 0.3 }, { z + 1.2, z + 1.4 }, ACCENT, kiosk)
	local screen = solid(
		"Screen",
		{ x - 2, x + 2 },
		{ 3.8, 7.4 },
		{ z + 0.3, z + 0.4 },
		DARK_GLASS,
		kiosk
	)
	screen.Material = Enum.Material.SmoothPlastic
	screen:AddTag("ShowdownTerminal")
	signText(screen, "Back", {
		-- 22 pixels keeps "SHOWDOWN" on one line of the 160-pixel screen. At 34 it wrapped and was cut.
		{ "SHOWDOWN", 22, "#FFFFFF", true },
		{ "Find a match", 20, "#65C7FF", false },
		{ "6 – 12 tuners", 16, "#AAB6C2", false },
	})
	prompt(screen, "Matchmaking", "Find Match", "Showdown Terminal")
end

local function addArena(model: any)
	local arena = Kit.folder("Arena", model)
	local back = NORTH - ARENA_DEPTH
	local w = ARENA_HALF_WIDTH
	local corridor = { back, NORTH - WALL }
	-- A short corridor behind the opening, closed by the arena's glass doors.
	solid("CorridorWall", { -w - WALL, -w }, { 0, ARENA_HEIGHT }, corridor, WALLS, arena)
	solid("CorridorWall", { w, w + WALL }, { 0, ARENA_HEIGHT }, corridor, WALLS, arena)
	solid(
		"CorridorRoof",
		{ -w - WALL, w + WALL },
		{ ARENA_HEIGHT, ARENA_HEIGHT + 1 },
		corridor,
		WALLS,
		arena
	)
	solid("BackWall", { -w, w }, { 0, ARENA_HEIGHT }, { back - WALL, back }, WALLS, arena)
	local portal = trim(
		"Portal",
		{ -w + 1, w - 1 },
		{ 0.5, ARENA_HEIGHT - 1 },
		{ back + 0.1, back + 0.3 },
		ACCENT,
		arena
	)
	portal.Transparency = 0.35
	local doors = { back + 3, back + 3.3 }
	solid("Doors", { -w + 0.5, -0.1 }, { 0, ARENA_HEIGHT - 0.5 }, doors, DARK_GLASS, arena)
	solid("Doors", { 0.1, w - 0.5 }, { 0, ARENA_HEIGHT - 0.5 }, doors, DARK_GLASS, arena)
	-- Blue strips framing the opening.
	local face = { NORTH - 0.1, NORTH + 0.2 }
	trim("Frame", { -w - 0.5, -w }, { 0, ARENA_HEIGHT }, face, ACCENT, arena)
	trim("Frame", { w, w + 0.5 }, { 0, ARENA_HEIGHT }, face, ACCENT, arena)
	trim("Frame", { -w - 0.5, w + 0.5 }, { ARENA_HEIGHT, ARENA_HEIGHT + 0.5 }, face, ACCENT, arena)

	local sign = solid("Sign", { -24, 24 }, { 21, 28.5 }, { NORTH, NORTH + 0.6 }, STEEL, arena)
	signText(sign, "Back", {
		{ "SHOWDOWN ARENA", 170, "#FFFFFF", true },
		{ "COMPETE  •  BUILD  •  WIN", 44, "#65C7FF", false },
	}, 2)
	trim("SignEdge", { -24, 24 }, { 20.6, 21 }, { NORTH + 0.1, NORTH + 0.7 }, ACCENT, arena)
	trim("SignEdge", { -24, 24 }, { 28.5, 28.9 }, { NORTH + 0.1, NORTH + 0.7 }, ACCENT, arena)

	terminal(-21, arena)
	terminal(21, arena)
end

local function addGarageDoor(model: any)
	local door = Kit.folder("GarageDoor", model)
	local x = HALF_WIDTH
	local h = GARAGE_HALF_WIDTH
	-- A closed roll-up door, its slats, and the console that opens the garage.
	local metal = { color = "#30363D", material = "Metal" }
	solid("Door", { x + 0.2, x + 0.8 }, { 0, GARAGE_HEIGHT }, { -h, h }, metal, door)
	for y = 2, GARAGE_HEIGHT - 2, 2 do
		trim(
			"Slat",
			{ x + 0.05, x + 0.2 },
			{ y - 0.08, y + 0.08 },
			{ -h + 0.4, h - 0.4 },
			STEEL,
			door
		)
	end
	trim("Frame", { x - 0.2, x }, { 0, GARAGE_HEIGHT + 0.4 }, { -h - 0.4, -h }, ACCENT, door)
	trim("Frame", { x - 0.2, x }, { 0, GARAGE_HEIGHT + 0.4 }, { h, h + 0.4 }, ACCENT, door)
	trim("Frame", { x - 0.2, x }, { GARAGE_HEIGHT, GARAGE_HEIGHT + 0.4 }, { -h, h }, ACCENT, door)

	local sign = solid("Sign", { x - 0.6, x }, { 18, 23 }, { -14, 14 }, STEEL, door)
	signText(sign, "Left", {
		{ "MY GARAGE", 110, "#FFFFFF", true },
		{ "PAINT  •  FITMENT  •  STANCE", 34, "#65C7FF", false },
	}, 2)

	local console = solid(
		"Console",
		{ x - 3, x - 1.6 },
		{ 0, 4.2 },
		{ -h - 3.5, -h - 1.5 },
		STEEL,
		door
	)
	local screen = trim(
		"ConsoleScreen",
		{ x - 3.1, x - 3 },
		{ 2.4, 4 },
		{ -h - 3.3, -h - 1.7 },
		ACCENT,
		door
	)
	screen.Transparency = 0.2
	prompt(console, "Garage", "Enter Garage", "My Garage")
end

local function addRankings(model: any)
	local wall = Kit.folder("Rankings", model)
	local x = -HALF_WIDTH
	local board = solid("Board", { x, x + 0.6 }, { 6, 24 }, { -24, 20 }, PANEL, wall)
	signText(board, "Right", {
		{ "SHOWDOWN RANKINGS", 90, "#FFFFFF", true },
		{ "SEASON 1  •  PRESEASON", 40, "#65C7FF", false },
		{ " ", 30, "#FFFFFF", false },
		{ "GLOBAL TOP TUNERS", 44, "#FFFFFF", true },
		{ "No ranked matches yet.", 36, "#AAB6C2", false },
		{ " ", 20, "#FFFFFF", false },
		{ "SEASON STANDINGS", 44, "#FFFFFF", true },
		{ "Rankings open with the first Showdown season.", 36, "#AAB6C2", false },
	}, 10)
	trim("Edge", { x + 0.6, x + 0.8 }, { 5.6, 6 }, { -24, 20 }, ACCENT, wall)
	trim("Edge", { x + 0.6, x + 0.8 }, { 24, 24.4 }, { -24, 20 }, ACCENT, wall)
end

-- A sofa whose back is on the side `facing` points away from (+1 faces +Z, -1 faces -Z).
local function sofa(x: number, z: number, length: number, facing: number, parent: any)
	local back = z - facing * 1.6
	solid(
		"Seat",
		{ x - length / 2, x + length / 2 },
		{ 0, 1.6 },
		{ z - 1.6, z + 1.6 },
		FABRIC,
		parent
	)
	solid(
		"Back",
		{ x - length / 2, x + length / 2 },
		{ 1.6, 3.6 },
		{ back - 0.5, back + 0.5 },
		FABRIC,
		parent
	)
end

local function addLounge(model: any)
	local lounge = Kit.folder("Lounge", model)
	for _, side in { -1, 1 } do
		local x = side * 36
		sofa(x, 24, 14, -1, lounge)
		sofa(x, 38, 14, -1, lounge)
		solid("Table", { x - 4, x + 4 }, { 0, 1.3 }, { 29, 33 }, DARK_GLASS, lounge)
		-- Glass screens between the lounge and the display floor, on steel posts.
		local near, far = side * 24, side * 50
		local x0, x1 = math.min(near, far), math.max(near, far)
		local glass = trim("Glass", { x0, x1 }, { 0.2, 8 }, { 13.9, 14.1 }, GLASS, lounge)
		glass.CanCollide = true
		for _, post in { x0, x1, (x0 + x1) / 2 } do
			solid("Post", { post - 0.25, post + 0.25 }, { 0, 8.4 }, { 13.75, 14.25 }, STEEL, lounge)
		end
		trim("Rail", { x0, x1 }, { 8, 8.4 }, { 13.75, 14.25 }, STEEL, lounge)
	end

	-- Concierge kiosks at the split. Players can also continue to the full-size doors.
	local concourse = Kit.folder("Concourse", model)
	for _, side in { -1, 1 } do
		local x = side * 12
		local garage = side > 0
		local tint = if garage then "#42C5E8" else "#AD80FC"
		local edge = { color = tint, material = "Neon" }
		solid("Foot", { x - 3, x + 3 }, { 0, 0.3 }, { 19, 22 }, PLATE, concourse)
		solid("Plinth", { x - 2.45, x + 2.45 }, { 0.3, 3.6 }, { 19.4, 21.6 }, STEEL, concourse)
		trim("Lip", { x - 2.5, x + 2.5 }, { 3.5, 3.63 }, { 19.3, 21.7 }, edge, concourse)
		local kiosk = solid(
			"Kiosk",
			{ x - 3.1, x + 3.1 },
			{ 3.65, 6.45 },
			{ 19.9, 21.1 },
			PANEL,
			concourse
		)
		if not garage then
			kiosk:AddTag("ShowdownTerminal")
		end
		signText(kiosk, "Back", {
			{ if garage then "TUNER SHOP" else "SHOWDOWN", 32, tint, true },
			{ if garage then "ENTER GARAGE" else "JOIN QUEUE", 19, "#F5FBFF", true },
		}, 8)
		prompt(
			kiosk,
			if garage then "Garage" else "Matchmaking",
			if garage then "Enter Garage" else "Find Match",
			if garage then "Tuner Shop" else "Showdown"
		)
		for i = 1, 4 do
			trim(
				"Louver",
				{ x - 2.1, x + 2.1 },
				{ 0.9 + i * 0.45, 1 + i * 0.45 },
				{ 21.61, 21.69 },
				PLATE,
				concourse
			)
		end
		for i = 0, 5 do
			local cx = side * (3.5 + i * 1.5)
			local cz = 30 - i * 1.42
			local dash = trim(
				"Inlay",
				{ cx - 0.1, cx + 0.1 },
				{ 0.019, 0.035 },
				{ cz - 0.65, cz + 0.65 },
				edge,
				concourse
			)
			dash.CFrame *= CFrame.Angles(0, -side * math.rad(46), 0)
		end
		-- Warm pool of light and timber acoustic slats behind each lounge.
		for i = 0, 12 do
			local sx = side * (26 + i * 1.68)
			trim(
				"Slat",
				{ sx - 0.38, sx + 0.38 },
				{ 0, 9.8 },
				{ 43.2, 43.6 },
				{ material = "Wood", color = "#92684D" },
				concourse
			)
		end
		local rail = trim(
			"Cove",
			{ side * 36 - 11, side * 36 + 11 },
			{ 9.8, 10.02 },
			{ 42.6, 43.6 },
			{ material = "Neon", color = "#D8AC73" },
			concourse
		)
		light("SurfaceLight", rail, {
			Face = Enum.NormalId.Bottom,
			Range = 16,
			Angle = 120,
			Color = Color3.fromHex("#FFD5A1"),
			Brightness = 1.2,
			Shadows = false,
		})
	end
	-- Floor guides from the arrival point to the platform, the arena and the garage.
	local guides = Kit.folder("Guides", model)
	trim("Guide", { -0.15, 0.15 }, { 0, 0.03 }, { 12, 40 }, ACCENT, guides)
	trim("Guide", { -0.15, 0.15 }, { 0, 0.03 }, { NORTH, PLATFORM_Z - 21 }, ACCENT, guides)
	trim("Guide", { 21, HALF_WIDTH }, { 0, 0.03 }, { -0.15, 0.15 }, ACCENT, guides)

	local spawn: any = marker(
		"SpawnLocation",
		"Spawn",
		Vector3.new(10, 0.2, 10),
		CFrame.lookAt(Vector3.new(0, 0.1, 32), Vector3.new(0, 0.1, 0)),
		model
	)
	spawn.Neutral = true
	spawn.Duration = 0
end

local function moveAll(model: any, frame: any)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CFrame = frame * item.CFrame
		end
	end
	model.WorldPivotData = frame
end

local function build(): any
	local model: any = Instance.new("Model")
	model.Name = "Showroom"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	addShell(model)
	gallery(model)
	addLights(model)
	addDisplay(model)
	addArena(model)
	addGarageDoor(model)
	addRankings(model)
	addLounge(model)

	moveAll(model, ORIGIN)
	return model
end

return build
