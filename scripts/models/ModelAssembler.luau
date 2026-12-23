--[[
	Turns the Blender export manifest and the asset ids given by Studio's importer into
	vehicle and part models. It reads and writes no files: see scripts/build-models.luau.
]]

local roblox = require("@lune/roblox")

local Kit = require("../blockouts/ModelKit")
local MaterialStyles = require("./MaterialStyles")
local ModelContract = require("../../src/shared/Vehicles/ModelContract")
local PartConfig = require("../../src/shared/Config/PartConfig")
local PartRules = require("../../src/shared/Vehicles/PartRules")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")
local VehicleRigs = require("./VehicleRigs")

local CFrame, Enum, Instance, Vector3 = roblox.CFrame, roblox.Enum, roblox.Instance, roblox.Vector3

-- Roblox does not allow a part to be thinner than this.
local MIN_SIZE = 0.001
local PIVOT_TOLERANCE = 0.001
-- The front of a glTF model is +Z and the front of a Roblox model is -Z, so Studio's importer
-- turns the mesh data around. This turns it back.
local IMPORT_TURN = CFrame.Angles(0, math.pi, 0)

export type MeshEntry = {
	mesh: string,
	material: string,
	center: { number },
	size: { number },
	triangles: number,
	-- The cyber cars carry baked PBR maps. `surface` names the texture set; a painted mesh
	-- has `colorMap = false`, so the part's Color (the player's paint) still shows.
	surface: string?,
	colorMap: boolean?,
}
export type Manifest = { [string]: { pivot: { number }, meshes: { MeshEntry } } }
export type Result = {
	-- Path below the assets folder, to model. Not usable if there are problems.
	models: { [string]: any },
	problems: { string },
	-- Assets no catalogue mentions, which the game would never use.
	unused: { string },
	-- Meshes with a texture set whose ids are not all recorded yet. They use MaterialStyles.
	untextured: { string },
}

-- The maps of a texture set, as named in art/texture-ids.json: "<set>_<map>".
local Packs = require("../TexturePacks")
local MAPS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }

local function isAssetId(value: unknown): boolean
	return type(value) == "string" and string.match(value, "^rbxassetid://%d+$") ~= nil
end

-- A SurfaceAppearance for `entry`, or nil while any of its maps has no id.
local function surfaceFor(entry: MeshEntry, textureIds: { [string]: unknown }): any?
	local surface = entry.surface
	if not surface then
		return nil
	end
	local appearance: any = Instance.new("SurfaceAppearance")
	for _, map in MAPS do
		if map == "ColorMap" and entry.colorMap == false then
			continue
		end
		local id = textureIds[`{surface}_{map}`]
		if not isAssetId(id) then
			return nil
		end
		appearance[map] = id
	end
	Packs.apply(appearance)
	return appearance
end

local ModelAssembler = {}

local function vehicleFor(id: string): any
	return VehicleConfig[id]
end

local function partFor(id: string): any
	return PartConfig[id]
end

local function buildMesh(entry: MeshEntry, meshId: string?, textureIds: { [string]: unknown }): any
	local size = Vector3.new(
		math.max(entry.size[1], MIN_SIZE),
		math.max(entry.size[2], MIN_SIZE),
		math.max(entry.size[3], MIN_SIZE)
	)
	local part: any = Instance.new("MeshPart")
	part.Name = entry.material
	-- Saved as MeshContent, the property that replaced it.
	if meshId then
		part.MeshId = meshId
	else
		part:SetAttribute("PreviewMesh", entry.mesh)
		part:AddTag("LocalImportPreview")
	end
	part.Size = size
	-- The mesh's own size. Roblox scales the mesh by Size / InitialSize.
	part.InitialSize = size
	part.CFrame = CFrame.new(entry.center[1], entry.center[2], entry.center[3]) * IMPORT_TURN
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	-- CollisionFidelity is not set because a .rbxm cannot store it. It has no effect here: a
	-- cosmetic part has collision, touch and queries off.
	Kit.applyStyle(part, MaterialStyles[entry.material])
	if entry.material == "Paint" then
		part:AddTag(ModelContract.PAINTABLE_TAG)
	end
	local appearance = surfaceFor(entry, textureIds)
	if appearance then
		appearance.Parent = part
	end
	return part
end

-- A body kit is modelled in car space. If its pivot were not the car's mounting point, the
-- part would appear shifted. A pivot at the origin means it was modelled around its own mount.
local function checkPivot(partId: string, pivot: { number }): { string }
	local problems: { string } = {}
	local part = partFor(partId)
	local position = Vector3.new(pivot[1], pivot[2], pivot[3])
	if not part or position.Magnitude < PIVOT_TOLERANCE then
		return problems
	end
	for vehicleId, rig in VehicleRigs.rigs do
		local vehicle = vehicleFor(vehicleId)
		if not vehicle or not PartRules.fits(part, vehicle) then
			continue
		end
		for _, name in ModelContract.attachmentsFor(part.slot) do
			local mount = rig.attachments[name]
			local target = Vector3.new(mount[1], mount[2], mount[3])
			if (position - target).Magnitude > PIVOT_TOLERANCE then
				table.insert(
					problems,
					`pivot {position} is not at {vehicleId}'s {name} attachment, {target}`
				)
			end
		end
	end
	return problems
end

local function checkMeshes(manifest: Manifest, meshIds: { [string]: unknown }): { string }
	local problems: { string } = {}
	for assetId, asset in manifest do
		if #asset.meshes == 0 then
			table.insert(problems, `{assetId}: has no meshes`)
		end
		for _, entry in asset.meshes do
			if not MaterialStyles[entry.material] then
				table.insert(problems, `{entry.mesh}: unknown material "{entry.material}"`)
			end
			local meshId = meshIds[entry.mesh]
			if meshId == nil then
				table.insert(problems, `{entry.mesh}: no asset id`)
			elseif type(meshId) ~= "string" or not string.match(meshId, "^rbxassetid://%d+$") then
				table.insert(problems, `{entry.mesh}: "{meshId}" is not like rbxassetid://123`)
			end
		end
	end
	return problems
end

local function buildVehicle(id: string, meshes: { any }): any
	local model: any = Instance.new("Model")
	model.Name = id
	local root = VehicleRigs.addRoot(model, VehicleRigs.rigs[id])
	local body = Kit.folder("Body", model)
	for _, part in meshes do
		VehicleRigs.attach(root, part)
		part.Parent = body
	end
	return model
end

local function buildPart(id: string, pivot: { number }, meshes: { any }): any
	local model: any = Instance.new("Model")
	model.Name = id
	-- Without a PrimaryPart, the pivot is the mounting point. WorldPivotData is the saved form of
	-- WorldPivot, which Lune would leave out of the file without any warning.
	model.WorldPivotData = CFrame.new(pivot[1], pivot[2], pivot[3])
	for _, part in meshes do
		Kit.makeCosmetic(part)
		part.Parent = model
	end
	return model
end

local function assemble(
	manifest: Manifest,
	meshIds: { [string]: unknown }?,
	textureIds: { [string]: unknown }?
): Result
	local textures = textureIds or {}
	local result: Result = {
		models = {},
		problems = if meshIds then checkMeshes(manifest, meshIds) else {},
		unused = {},
		untextured = {},
	}
	if #result.problems > 0 then
		table.sort(result.problems)
		return result
	end

	for id, asset in manifest do
		local vehicle = vehicleFor(id)
		if vehicle and not VehicleRigs.rigs[id] then
			table.insert(result.problems, `{id}: has no entry in scripts/models/VehicleRigs.luau`)
			continue
		end

		local meshes = {}
		for _, entry in asset.meshes do
			local part =
				buildMesh(entry, if meshIds then meshIds[entry.mesh] :: string else nil, textures)
			if entry.surface and not part:FindFirstChildOfClass("SurfaceAppearance") then
				table.insert(result.untextured, entry.mesh)
			end
			table.insert(meshes, part)
		end

		local found: { string }
		if vehicle then
			local model = buildVehicle(id, meshes)
			result.models[`Vehicles/{id}.rbxm`] = model
			found = ModelContract.check(model, vehicle)
		else
			local model = buildPart(id, asset.pivot, meshes)
			result.models[`Parts/{id}.rbxm`] = model
			found = ModelContract.checkPart(model)
			for _, problem in checkPivot(id, asset.pivot) do
				table.insert(found, problem)
			end
			if not partFor(id) then
				table.insert(result.unused, id)
			end
		end
		for _, problem in found do
			table.insert(result.problems, `{id}: {problem}`)
		end
	end

	table.sort(result.problems)
	table.sort(result.unused)
	table.sort(result.untextured)
	return result
end

function ModelAssembler.assemble(
	manifest: Manifest,
	meshIds: { [string]: unknown },
	textureIds: { [string]: unknown }?
): Result
	return assemble(manifest, meshIds or {}, textureIds)
end

-- Only the isolated Studio review project supplies geometry from the prepared GLB at runtime.
function ModelAssembler.preview(manifest: Manifest): Result
	return assemble(manifest, nil, nil)
end

return ModelAssembler
