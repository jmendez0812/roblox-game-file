--[[
	Gives props of the lobby the detailed models from art/garage, where they have been uploaded.

	A prop keeps its place, prompts and collision: only its look changes. Its visible Parts are
	removed, or, when they are also what collides, kept as invisible blockers. A prop whose models
	are not all uploaded, or were changed after uploading, keeps its Parts.

	It reads no files: scripts/blockouts/GarageLobby.luau passes it art/garage's placements.json
	(garage_pipeline.py place), assets.json, mesh-ids.json and texture-ids.json. Positions there are
	in Blender's axes.
]]

local roblox = require("@lune/roblox")

local CFrame, Color3, Enum, Instance, Vector3 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.Vector3

-- The front of a glTF model is +Z and the front of a Roblox model is -Z, so Studio's importer
-- turns the mesh data around. This turns it back, as in scripts/models/ModelAssembler.luau.
local IMPORT_TURN = CFrame.Angles(0, math.pi, 0)
local MAPS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }
-- The color of a glowing model, the same as the lobby's M_Light_Emissive.
local GLOW = Color3.fromRGB(236, 244, 255)
local MIN_SIZE = 0.001

export type Place = {
	asset: string,
	at: { number },
	yaw: number?,
	tilt: number?,
	scale: number?,
	tint: { number }?,
}
export type Placements = {
	room: string,
	replaced: { string },
	props: { [string]: { Place } },
	scenery: { Place },
	lights: { { number } },
	lightSize: number,
}
export type Asset = { low: { number }, high: { number }, shape: string, set: string? }
export type Data = {
	placements: Placements,
	assets: { [string]: Asset },
	meshIds: { [string]: { id: string, shape: string } },
	textureIds: { [string]: string },
}
export type Report = {
	skinned: { string },
	keptParts: { string },
	scenery: number,
	lights: number,
}

local GarageSkins = {}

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

local function firstProblem(places: { Place }, data: Data): string?
	for _, place in places do
		local problem = GarageSkins.problemWith(place.asset, data)
		if problem then
			return problem
		end
	end
	return nil
end

function GarageSkins.apply(garage: any, data: Data): Report
	local report: Report = { skinned = {}, keptParts = {}, scenery = 0, lights = 0 }
	local placements = data.placements
	local origin = pivotOf(garage)
	local folder: any = Instance.new("Folder")
	folder.Name = "Skins"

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

	-- The hexagon lights replace the wing's old light bars, and their light comes from under them.
	if hexes and #placements.lights > 0 then
		for _, item in garage:GetDescendants() do
			for _, prefix in placements.replaced do
				if item:IsA("Model") and string.sub(item.Name, 1, #prefix) == prefix then
					item:Destroy()
				end
			end
		end
		garage:SetAttribute("ReplacedFixtures", table.concat(placements.replaced, ","))
		local lights: any = Instance.new("Folder")
		lights.Name = "SkinLights"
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
		lights.Parent = garage
	end
	folder.Parent = garage
	return report
end

return GarageSkins
