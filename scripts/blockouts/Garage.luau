--[[
	Blockout of the central garage: one room with a display bay for each player.
	Each bay's -Z direction points at the aisle, which is the way its car will face.
]]

local roblox = require("@lune/roblox")

local Kit = require("./ModelKit")

local CFrame, Color3, Enum, Instance, UDim2 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.UDim2

local BAYS_PER_ROW = 6
local BAY_SPACING = 15
local BAY_SIZE = { width = 10, length = 19, height = 0.3 }
local ROW_Z = 23

local HALF_WIDTH = 58
local HALF_DEPTH = 41
local HEIGHT = 18

local FLOOR: Kit.Style = { color = "#2A2D32", material = "Concrete" }
local WALL: Kit.Style = { color = "#33373D", material = "SmoothPlastic" }
local PANEL: Kit.Style = { color = "#24272C", material = "Metal" }
local CEILING: Kit.Style = { color = "#1C1E22", material = "SmoothPlastic" }
local BAY: Kit.Style = { color = "#3A3E45", material = "SmoothPlastic", reflectance = 0.05 }
local ACCENT: Kit.Style = { color = "#28B9DC", material = "Neon" }
local LAMP: Kit.Style = { color = "#F4F8FF", material = "Neon" }

local function addSign(wall: any)
	local gui: any = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Left
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = wall

	local label: any = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.7, 0.28)
	label.Position = UDim2.fromScale(0.15, 0.3)
	label.Text = "AUTOMOTIVE SHOWDOWN"
	label.TextColor3 = Color3.fromRGB(240, 244, 248)
	label.TextScaled = true
	label.FontFace = roblox.Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.Bold,
		Enum.FontStyle.Normal
	)
	label.Parent = gui
end

local function addBay(index: number, x: number, rowSign: number, bays: any, lamps: any, trim: any)
	local z = ROW_Z * rowSign
	local halfWidth, halfLength = BAY_SIZE.width / 2, BAY_SIZE.length / 2

	local pad = Kit.block(
		string.format("Bay%02d", index),
		{ x - halfWidth, x + halfWidth },
		{ 0, BAY_SIZE.height },
		{ z - halfLength, z + halfLength },
		BAY
	)
	if rowSign < 0 then
		pad.CFrame = pad.CFrame * CFrame.Angles(0, math.pi, 0)
	end
	pad.Parent = bays

	local edge = z - rowSign * halfLength
	Kit.block(
		`{pad.Name}Edge`,
		{ x - halfWidth, x + halfWidth },
		{ 0, BAY_SIZE.height + 0.02 },
		{ edge - 0.1, edge + 0.1 },
		ACCENT
	).Parent =
		trim

	local lamp = Kit.block(
		`{pad.Name}Lamp`,
		{ x - 0.4, x + 0.4 },
		{ HEIGHT - 0.5, HEIGHT - 0.2 },
		{ z - 7, z + 7 },
		LAMP
	)
	lamp.CastShadow = false
	local light: any = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 110
	light.Range = 26
	light.Brightness = 0.8
	light.Color = Color3.fromRGB(255, 244, 228)
	light.Shadows = false
	light.Parent = lamp
	lamp.Parent = lamps
end

local function build(): any
	local garage: any = Instance.new("Model")
	garage.Name = "Garage"

	local structure = Kit.folder("Structure", garage)
	local trim = Kit.folder("Trim", garage)
	local lamps = Kit.folder("Lamps", garage)
	local bays = Kit.folder("Bays", garage)

	local x, z = { -HALF_WIDTH, HALF_WIDTH }, { -HALF_DEPTH, HALF_DEPTH }
	local wallY = { 0, HEIGHT }
	local eastWall = Kit.block("EastWall", { HALF_WIDTH, HALF_WIDTH + 1 }, wallY, z, WALL)
	addSign(eastWall)
	for _, part in
		{
			Kit.block("Floor", x, { -1, 0 }, z, FLOOR),
			Kit.block("Ceiling", x, { HEIGHT, HEIGHT + 1 }, z, CEILING),
			Kit.block("NorthWall", x, wallY, { -HALF_DEPTH - 1, -HALF_DEPTH }, WALL),
			Kit.block("SouthWall", x, wallY, { HALF_DEPTH, HALF_DEPTH + 1 }, WALL),
			Kit.block("WestWall", { -HALF_WIDTH - 1, -HALF_WIDTH }, wallY, z, WALL),
			eastWall,
			Kit.block("NorthPanel", x, { 0, 4 }, { -HALF_DEPTH, -HALF_DEPTH + 0.3 }, PANEL),
			Kit.block("SouthPanel", x, { 0, 4 }, { HALF_DEPTH - 0.3, HALF_DEPTH }, PANEL),
		}
	do
		part.Parent = structure
	end

	Kit.block("NorthStripe", x, { 4, 4.15 }, { -HALF_DEPTH, -HALF_DEPTH + 0.35 }, ACCENT).Parent =
		trim
	Kit.block("SouthStripe", x, { 4, 4.15 }, { HALF_DEPTH - 0.35, HALF_DEPTH }, ACCENT).Parent =
		trim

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
	spawn.Size = roblox.Vector3.new(10, 0.2, 10)
	-- Turned to look along the aisle, toward the sign on the east wall.
	spawn.CFrame = CFrame.new(-48, 0.1, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	spawn.Color = Color3.fromHex("#2F3339")
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Neutral = true
	spawn.Parent = garage

	for _, descendant in garage:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
	return garage
end

return build
