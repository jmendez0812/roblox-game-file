--[[
	Gives props of the lobby the detailed models from art/garage, where they have been uploaded.

	A prop keeps its place, prompts and collision: only its look changes. Its visible Parts are
	removed, or, when they are also what collides, kept as invisible blockers. A prop whose models
	are not all uploaded, or were changed after uploading, keeps its Parts.

	The wing's floor and roof get tiling textures as MaterialVariants (GarageSkins.materials, saved
	in MaterialService). Its walls are shared with other rooms, so thin facings cover their Aero side.

	GarageSkins.load reads art/garage's placements.json (garage_pipeline.py place), assets.json,
	mesh-ids.json and texture-ids.json. Positions there are in Blender's axes.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local CFrame, Color3, Enum, Instance, Vector3 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.Vector3

-- The front of a glTF model is +Z and the front of a Roblox model is -Z, so Studio's importer
-- turns the mesh data around. This turns it back, as in scripts/models/ModelAssembler.luau.
local IMPORT_TURN = CFrame.Angles(0, math.pi, 0)
local Packs = require("../TexturePacks")
local MAPS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }
-- The color of a glowing model, the same as the lobby's M_Light_Emissive.
local GLOW = Color3.fromRGB(236, 244, 255)
local MIN_SIZE = 0.001
local ART = "art/garage"
-- The names of the tiling materials start with this, then the texture set.
local VARIANT_PREFIX = "GK_"
-- A wall facing is this thick, and stands this far off the wall, so the two never flicker.
local FACING_THICKNESS, FACING_GAP = 0.04, 0.02

export type Place = {
	asset: string,
	at: { number },
	yaw: number?,
	tilt: number?,
	scale: number?,
	tint: { number }?,
	-- False where the model's shadow costs too much to draw (see BLENDER_WORKFLOW.md).
	shadow: boolean?,
}
export type Placements = {
	room: string,
	replaced: { string },
	props: { [string]: { Place } },
	scenery: { Place },
	lights: { { number } },
	lightSize: number,
	surfaces: { [string]: string }?,
	walls: { tile: string, names: { string }, low: { number }, high: { number } }?,
	tile: number?,
}
export type Asset = { low: { number }, high: { number }, shape: string, set: string? }
export type Data = {
	placements: { rooms: { Placements } },
	assets: { [string]: Asset },
	meshIds: { [string]: { id: string, shape: string } },
	textureIds: { [string]: string },
}
export type Report = {
	skinned: { string },
	keptParts: { string },
	scenery: number,
	lights: number,
	surfaces: number,
	facings: number,
}

local GarageSkins = {}

local function readJson(path: string): any
	return if fs.isFile(path) then serde.decode("json", fs.readFile(path)) else {}
end

-- What the lobby build needs from art/garage. Missing files read as empty: nothing is skinned.
function GarageSkins.load(): Data
	return {
		placements = readJson(`{ART}/placements.json`),
		assets = readJson(`{ART}/assets.json`),
		meshIds = readJson(`{ART}/mesh-ids.json`),
		textureIds = readJson(`{ART}/texture-ids.json`),
	}
end

-- A model's pivot. Lune keeps it in WorldPivotData, which is empty for one never moved.
local function pivotOf(model: any): any
	return model.WorldPivotData or CFrame.new()
end

-- A Blender position, (x, y, z) with z up, in Roblox's axes.
function GarageSkins.toRoblox(at: { number }): any
	return Vector3.new(at[1], at[3], -at[2])
end

-- Where a placed model's MeshPart goes, from the frame it is placed in, and its size.
function GarageSkins.frameOf(place: Place, asset: Asset, frame: any): (any, any)
	local scale = place.scale or 1
	local low, high = asset.low, asset.high
	local center = GarageSkins.toRoblox({
		(low[1] + high[1]) / 2,
		(low[2] + high[2]) / 2,
		(low[3] + high[3]) / 2,
	}) * scale
	local size = Vector3.new(
		math.max((high[1] - low[1]) * scale, MIN_SIZE),
		math.max((high[3] - low[3]) * scale, MIN_SIZE),
		math.max((high[2] - low[2]) * scale, MIN_SIZE)
	)
	local turn = CFrame.Angles(0, math.rad(place.yaw or 0), 0)
		* CFrame.Angles(math.rad(place.tilt or 0), 0, 0)
	local at = CFrame.new(GarageSkins.toRoblox(place.at))
	return frame * at * turn * CFrame.new(center) * IMPORT_TURN, size
end

-- Why the model `name` cannot be used yet, or nil.
function GarageSkins.problemWith(name: string, data: Data): string?
	local asset, uploaded = data.assets[name], data.meshIds[name]
	if not asset then
		return `{name} is not in assets.json`
	elseif not uploaded then
		return `{name} is not uploaded`
	elseif uploaded.shape ~= asset.shape then
		return `{name} changed after it was uploaded`
	end
	local set = asset.set
	for _, map in MAPS do
		-- An all-black metalness map is not uploaded: no map means not metal.
		local id = if set then data.textureIds[`{set}_{map}`] else nil
		if set and map ~= "MetalnessMap" and not string.match(id or "", "^rbxassetid://%d+$") then
			return `{set}_{map} is not uploaded`
		end
	end
	return nil
end

local function meshFor(place: Place, data: Data, frame: any): any
	local asset = data.assets[place.asset]
	local scale = place.scale or 1
	local cframe, size = GarageSkins.frameOf(place, asset, frame)
	local part: any = Instance.new("MeshPart")
	part.Name = place.asset
	part.MeshId = data.meshIds[place.asset].id
	part.Size = size
	-- The mesh's own size. Roblox scales the mesh by Size / InitialSize.
	part.InitialSize = size / scale
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	part.CastShadow = place.shadow ~= false
	if asset.set then
		part.Material = Enum.Material.SmoothPlastic
		local appearance: any = Instance.new("SurfaceAppearance")
		for _, map in MAPS do
			local id = data.textureIds[`{asset.set}_{map}`]
			if id and id ~= "" then
				appearance[map] = id
			end
		end
		if place.tint then
			appearance.Color = Color3.new(place.tint[1], place.tint[2], place.tint[3])
		end
		appearance:SetAttribute("FinishSet", asset.set)
		Packs.apply(appearance)
		appearance.Parent = part
	else
		part.Material = Enum.Material.Neon
		part.Color = GLOW
		part.CastShadow = false
	end
	return part
end

-- Removes what a skinned prop showed. Parts that collide for it stay, unseen.
local function hideParts(prop: any)
	local proxy = prop:FindFirstChild("COL_Proxy")
	local hitbox: any = nil
	for _, part in prop:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		if proxy or not part.CanCollide then
			part:Destroy()
			continue
		end
		if not hitbox then
			-- Named so that GarageSetup does not recognise it and show it again at run time.
			hitbox = Instance.new("Model")
			hitbox.Name = "SkinHitbox"
			hitbox.Parent = prop
		end
		part.Name = "Hitbox"
		part.Transparency = 1
		part.CastShadow = false
		part.Parent = hitbox
	end
end

-- The texture sets the floors, roofs and walls of these rooms use.
local function tiles(rooms: { Placements }): { string }
	local list = {}
	local function add(tile: string)
		if not table.find(list, tile) then
			table.insert(list, tile)
		end
	end
	for _, placements in rooms do
		for _, tile in placements.surfaces or {} do
			add(tile)
		end
		if placements.walls then
			add(placements.walls.tile)
		end
	end
	table.sort(list)
	return list
end

local function roomsOf(data: Data): { Placements }
	local rooms = (data.placements :: any).rooms
	if type(rooms) ~= "table" then
		error("placements.json is from an older build: run garage_pipeline.py place", 0)
	end
	return rooms
end

local function tileReady(tile: string, data: Data): boolean
	for _, map in MAPS do
		local id = data.textureIds[`{tile}_{map}`] or ""
		if map ~= "MetalnessMap" and not string.match(id, "^rbxassetid://%d+$") then
			return false
		end
	end
	return true
end

-- The tiling materials, for MaterialService, or nil while any of their maps has no id.
function GarageSkins.materials(data: Data): any?
	local rooms = roomsOf(data)
	local list = tiles(rooms)
	if #list == 0 then
		return nil
	end
	local folder: any = Instance.new("Folder")
	folder.Name = "GarageMaterials"
	for _, tile in list do
		if not tileReady(tile, data) then
			return nil
		end
		local variant: any = Instance.new("MaterialVariant")
		variant.Name = VARIANT_PREFIX .. tile
		variant.BaseMaterial = if tile == "AeroFloor"
			then Enum.Material.Concrete
			else Enum.Material.SmoothPlastic
		variant.StudsPerTile = if tile == "AeroFloor"
			then 12
			elseif rooms[1] then rooms[1].tile or 16
			else 16
		for _, map in MAPS do
			local id = data.textureIds[`{tile}_{map}`]
			if id and id ~= "" then
				variant[map] = id
			end
		end
		Packs.apply(variant)
		variant.Parent = folder
	end
	return folder
end

local function startsWithAny(name: string, prefixes: { string }): boolean
	for _, prefix in prefixes do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- Gives a part a tiling material. The attribute tells GarageSetup to keep it at run time.
local function surface(part: any, tile: string)
	part.Material = if tile == "AeroFloor"
		then Enum.Material.Concrete
		else Enum.Material.SmoothPlastic
	part.MaterialVariant = VARIANT_PREFIX .. tile
	part.Color = Color3.new(1, 1, 1)
	part:SetAttribute("SkinVariant", VARIANT_PREFIX .. tile)
end

-- The facing that covers the room's side of a wall piece, or nil if the piece does not border it.
-- `piece` is the piece's frame and size in the lobby's own space; low and high bound the room.
function GarageSkins.facing(frame: any, size: any, low: any, high: any): (any?, any?)
	local center = frame.Position
	local pieceLow, pieceHigh = center - size / 2, center + size / 2
	local room = (low + high) / 2
	-- A wall is thin across one axis and runs along the other.
	local across = if size.X < size.Z then "X" else "Z"
	local along = if across == "X" then "Z" else "X"
	local sign = if room[across] > center[across] then 1 else -1
	local face = center[across] + sign * size[across] / 2
	if face < low[across] - 1 or face > high[across] + 1 then
		return nil, nil
	end
	local from = Vector3.new(
		math.max(pieceLow.X, low.X),
		math.max(pieceLow.Y, low.Y),
		math.max(pieceLow.Z, low.Z)
	)
	local to = Vector3.new(
		math.min(pieceHigh.X, high.X),
		math.min(pieceHigh.Y, high.Y),
		math.min(pieceHigh.Z, high.Z)
	)
	if to.Y - from.Y < 0.05 or to[along] - from[along] < 0.05 then
		return nil, nil
	end
	local middle = (from + to) / 2
	local offset = face + sign * (FACING_GAP + FACING_THICKNESS / 2)
	if across == "X" then
		return CFrame.new(offset, middle.Y, middle.Z),
			Vector3.new(FACING_THICKNESS, to.Y - from.Y, to.Z - from.Z)
	end
	return CFrame.new(middle.X, middle.Y, offset),
		Vector3.new(to.X - from.X, to.Y - from.Y, FACING_THICKNESS)
end

local function addSurfaces(
	garage: any,
	placements: Placements,
	data: Data,
	folder: any,
	report: Report
)
	for _, tile in tiles({ placements }) do
		if not tileReady(tile, data) then
			return
		end
	end
	local origin = pivotOf(garage)
	local walls = placements.walls
	local facings: any = Instance.new("Model")
	facings.Name = "WallFacings"
	local low, high
	if walls then
		local a, b = GarageSkins.toRoblox(walls.low), GarageSkins.toRoblox(walls.high)
		low = Vector3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
		high = Vector3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
	end
	for _, part in garage:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local holder = if part.Parent then part.Parent.Name else ""
		for prefix, tile in placements.surfaces or {} do
			if startsWithAny(part.Name, { prefix }) or startsWithAny(holder, { prefix }) then
				surface(part, tile)
				report.surfaces += 1
			end
		end
		if walls and startsWithAny(part.Name, walls.names) then
			local frame, size =
				GarageSkins.facing(origin:ToObjectSpace(part.CFrame), part.Size, low, high)
			if frame then
				local facing: any = Instance.new("Part")
				facing.Name = "WallFacing"
				facing.Size = size
				facing.CFrame = origin * frame
				facing.Anchored = true
				facing.CanCollide = false
				facing.CanQuery = false
				facing.CanTouch = false
				facing.CastShadow = false
				facing.TopSurface = Enum.SurfaceType.Smooth
				facing.BottomSurface = Enum.SurfaceType.Smooth
				facing.MaterialVariant = VARIANT_PREFIX .. walls.tile
				facing.Material = Enum.Material.SmoothPlastic
				facing.Color = Color3.new(1, 1, 1)
				facing.Parent = facings
				report.facings += 1
			end
		end
	end
	facings.Parent = folder
end

local function firstProblem(places: { Place }, data: Data): string?
	for _, place in places do
		local problem = GarageSkins.problemWith(place.asset, data)
		if problem then
			return problem
		end
	end
	return nil
end

-- One room: its props, other models, lights and surfaces. `skins` and `lights` are the garage's
-- folders; the room's own go inside them, named after the room. Returns the prefixes it replaced.
local function applyRoom(
	garage: any,
	placements: Placements,
	data: Data,
	skins: any,
	lightFolder: any,
	report: Report
): { string }
	local origin = pivotOf(garage)
	local folder: any = Instance.new("Folder")
	folder.Name = placements.room

	local props = {}
	for _, item in garage:GetDescendants() do
		if item:IsA("Model") and item:GetAttribute("Room") == placements.room then
			table.insert(props, item)
		end
	end
	table.sort(props, function(a, b)
		return a.Name < b.Name
	end)
	for _, prop in props do
		local places = placements.props[prop:GetAttribute("Prop")]
		if not places then
			continue
		end
		local problem = firstProblem(places, data)
		if problem then
			table.insert(report.keptParts, `{prop.Name}: {problem}`)
			continue
		end
		local skin: any = Instance.new("Model")
		skin.Name = `Skin_{prop.Name}`
		for _, place in places do
			meshFor(place, data, pivotOf(prop)).Parent = skin
		end
		skin.Parent = folder
		hideParts(prop)
		table.insert(report.skinned, prop.Name)
	end

	local scenery: any = Instance.new("Model")
	scenery.Name = "Scenery"
	local hexes = true
	for _, place in placements.scenery do
		if GarageSkins.problemWith(place.asset, data) then
			hexes = hexes and not string.match(place.asset, "^HexLight")
			continue
		end
		meshFor(place, data, origin).Parent = scenery
		report.scenery += 1
	end
	scenery.Parent = folder

	-- The hexagon lights replace the room's old light bars, and their light comes from under them.
	local replaced = {}
	if hexes and #placements.lights > 0 then
		for _, item in garage:GetDescendants() do
			for _, prefix in placements.replaced do
				if item:IsA("Model") and string.sub(item.Name, 1, #prefix) == prefix then
					item:Destroy()
				end
			end
		end
		replaced = placements.replaced
		local lights: any = Instance.new("Folder")
		lights.Name = placements.room
		for index, at in placements.lights do
			local part: any = Instance.new("Part")
			part.Name = string.format("SkinLight_%02d", index)
			part.Size = Vector3.new(placements.lightSize, 0.05, placements.lightSize)
			part.CFrame = origin * CFrame.new(GarageSkins.toRoblox(at))
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Transparency = 1
			part.Parent = lights
			report.lights += 1
		end
		lights.Parent = lightFolder
	end
	addSurfaces(garage, placements, data, folder, report)
	folder.Parent = skins
	return replaced
end

-- Every room of `data`, in order. Returns each room's report, by room.
function GarageSkins.apply(garage: any, data: Data): { [string]: Report }
	local rooms = roomsOf(data)
	local skins: any = Instance.new("Folder")
	skins.Name = "Skins"
	local lights: any = Instance.new("Folder")
	lights.Name = "SkinLights"
	local reports: { [string]: Report } = {}
	local replaced: { string } = {}
	for _, placements in rooms do
		local report: Report =
			{ skinned = {}, keptParts = {}, scenery = 0, lights = 0, surfaces = 0, facings = 0 }
		for _, prefix in applyRoom(garage, placements, data, skins, lights, report) do
			table.insert(replaced, prefix)
		end
		reports[placements.room] = report
	end
	skins.Parent = garage
	if #lights:GetChildren() > 0 then
		lights.Parent = garage
		garage:SetAttribute("ReplacedFixtures", table.concat(replaced, ","))
	end
	return reports
end

return GarageSkins
