--[[
	Reads the ids that Studio gave the garage's meshes when exports/garage/aero.glb was imported.
	It reads and writes no files: see scripts/read-garage-ids.luau.
]]

local SIZE_TOLERANCE = 0.02

-- An entry of art/garage/assets.json. Sizes are in Blender's axes, where up is the third number.
export type Asset = { low: { number }, high: { number }, shape: string }
-- `shape` says which version of the mesh was uploaded.
export type Uploaded = { id: string, shape: string }
export type Result = { ids: { [string]: Uploaded }, problems: { string } }

local GarageMeshIds = {}

-- The asset that `part` came from. The importer may name the part after the mesh, or put it in a
-- model with that name.
local function assetOf(part: any, assets: { [string]: Asset }): string?
	if assets[part.Name] then
		return part.Name
	end
	local holder = part.Parent
	return if holder and holder:IsA("Model") and assets[holder.Name] then holder.Name else nil
end

local function sizeOf(asset: Asset): { number }
	local low, high = asset.low, asset.high
	return { high[1] - low[1], high[3] - low[3], high[2] - low[2] }
end

-- `uploaded` is the ids recorded before. A mesh uploaded in its current shape keeps its id, so an import
-- only needs the meshes that are new or changed.
function GarageMeshIds.collect(
	root: any,
	assets: { [string]: Asset },
	uploaded: { [string]: Uploaded }?
): Result
	local result: Result = { ids = {}, problems = {} }
	local seen: { [string]: boolean } = {}
	for name, entry in uploaded or {} do
		if assets[name] and entry.shape == assets[name].shape then
			result.ids[name] = entry
			seen[name] = true
		end
	end
	for _, part in root:GetDescendants() do
		local name = if part:IsA("MeshPart") then assetOf(part, assets) else nil
		if not name then
			continue
		end
		local asset = assets[name]
		local size = sizeOf(asset)
		local off = math.max(
			math.abs(part.Size.X - size[1]),
			math.abs(part.Size.Y - size[2]),
			math.abs(part.Size.Z - size[3])
		)
		if seen[name] then
			table.insert(result.problems, `{name} is in the place more than once`)
		elseif off > SIZE_TOLERANCE then
			local expected = string.format("%.2f, %.2f, %.2f", size[1], size[2], size[3])
			table.insert(
				result.problems,
				`{name} is {part.Size}, not {expected}. Was Scale Unit set to Stud?`
			)
		elseif not string.match(part.MeshId, "^rbxassetid://%d+$") then
			table.insert(result.problems, `{name} has no uploaded id, only "{part.MeshId}"`)
		else
			result.ids[name] = { id = part.MeshId, shape = asset.shape }
		end
		seen[name] = true
	end
	for name in assets do
		if not seen[name] then
			table.insert(result.problems, `{name} was not found`)
		end
	end
	table.sort(result.problems)
	return result
end

return GarageMeshIds
