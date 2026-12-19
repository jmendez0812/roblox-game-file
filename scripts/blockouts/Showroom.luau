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

local ACCENT_HEX = "#299DFF"

-- Dark grey, not black: the room still reads as dark industrial, but its walls catch the light.
local FLOOR: Kit.Style = { color = "#2B2F35", material = "Concrete", reflectance = 0.06 }
local WALLS: Kit.Style = { color = "#353A41", material = "Concrete" }
local PANEL: Kit.Style = { color = "#202832", material = "SmoothPlastic" }
local STEEL: Kit.Style = { color = "#101215", material = "Metal" }
local PLATE: Kit.Style = { color = "#2B3036", material = "DiamondPlate", reflectance = 0.06 }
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

	-- South and west walls are whole.
	solid(
		"WallSouth",
		{ outerWest, outerEast },
		{ 0, HEIGHT },
		{ SOUTH, SOUTH + WALL },
		WALLS,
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
		{ Range = 55, Brightness = 1.4, Color = Color3.fromHex("#FFF7EE"), Shadows = true }
	)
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

	disc("Plinth", 40, 0, 0.6, at, { color = "#15181C", material = "Concrete" }, display)
	local ring = disc("LightRing", 35, 0.6, 0.8, at, ACCENT, display)
	ring.CanCollide = false
	ring.CastShadow = false
	disc("Turntable", 34, 0.8, 1.6, at, PLATE, display)

	marker("Part", "CarMount", Vector3.new(2, 0.2, 2), CFrame.new(0, 1.5, PLATFORM_Z), display)
	-- Keeps players off the turntable, so nobody stands inside the car.
	local barrier =
		disc("Barrier", 30, 1.6, 9, at, { color = "#000000", transparency = 1 }, display)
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
			Brightness = 0.9,
			Color = Color3.fromHex("#FFFAF4"),
			Shadows = true,
		})
	end

	-- Where the menu camera looks from. It looks at the car.
	marker(
		"Part",
		"MenuCamera",
		Vector3.new(1, 1, 1),
		CFrame.lookAt(Vector3.new(-9, 7.5, 22), Vector3.new(0, 3.2, PLATFORM_Z)),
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
		{ "TUNE  •  CUSTOMIZE  •  DRIVE", 34, "#65C7FF", false },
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
