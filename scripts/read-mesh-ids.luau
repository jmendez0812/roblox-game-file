--[[
	Writes art/mesh-ids.json from a place that art/export/models.glb was imported into.

	Usage: lune run scripts/read-mesh-ids <saved place.rbxl> [manifest]
	Nothing is written unless every mesh in the manifest was found, at the size it was exported.
	With the default manifest, mesh-ids.json is replaced. With another one, such as
	art/export/cars_manifest.json, its ids are added and every id already recorded is kept.

	Studio names each imported part after its Blender mesh and puts it in a model with the
	object's name, which is the name the manifest uses. A mesh with two materials becomes two
	parts in that model, and the second one's name is the first one's with a 2 added.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local OUTPUT = process.args[3] or "art/mesh-ids.json"
local DEFAULT_MANIFEST = "art/export/manifest.json"
local SIZE_TOLERANCE = 0.01

local placePath = process.args[1]
if not placePath then
	print("Usage: lune run scripts/read-mesh-ids <saved place.rbxl>")
	process.exit(1)
end

local manifestPath = process.args[2] or DEFAULT_MANIFEST
local merging = manifestPath ~= DEFAULT_MANIFEST
local manifest: any = serde.decode("json", fs.readFile(manifestPath))
-- The manifest entries made from each Blender object, in material order.
local expected: { [string]: { any } } = {}
for _, asset in manifest do
	for _, entry in asset.meshes do
		local object = string.match(entry.mesh, "^.-__[^_]+") :: string
		expected[object] = expected[object] or {}
		table.insert(expected[object], entry)
	end
end

local function isExportedSize(part: any, size: { number }): boolean
	return math.abs(part.Size.X - size[1]) < SIZE_TOLERANCE
		and math.abs(part.Size.Y - size[2]) < SIZE_TOLERANCE
		and math.abs(part.Size.Z - size[3]) < SIZE_TOLERANCE
end

local ids: { [string]: string } = {}
local problems: { string } = {}
local place: any = roblox.deserializePlace(fs.readFile(placePath))
local count = 0
for _, model in place:GetService("Workspace"):GetDescendants() do
	local entries = expected[model.Name]
	if not entries or not (model:IsA("Model") or model:IsA("MeshPart")) then
		continue
	end
	-- A Studio wrapper and its child may both carry the exported object name.
	if
		model:IsA("MeshPart")
		and model.Parent
		and model.Parent:IsA("Model")
		and expected[model.Parent.Name]
	then
		continue
	end
	local parts = {}
	if model:IsA("MeshPart") then
		table.insert(parts, model)
	end
	for _, child in model:GetChildren() do
		if child:IsA("MeshPart") then
			table.insert(parts, child)
		end
	end
	if #parts ~= #entries then
		table.insert(problems, `{model.Name} has {#parts} meshes, not {#entries}`)
		continue
	end
	table.sort(parts, function(a, b)
		return #a.Name < #b.Name
	end)
	for index, entry in entries do
		local part = parts[index]
		if not string.match(part.MeshId, "^rbxassetid://[1-9]%d*$") then
			table.insert(problems, `{entry.mesh} needs a published mesh ID`)
		elseif ids[entry.mesh] then
			table.insert(problems, `{entry.mesh} was imported more than once`)
		elseif not isExportedSize(part, entry.size) then
			table.insert(
				problems,
				`{entry.mesh} is {part.Size}, not {table.concat(entry.size, ", ")}`
			)
		else
			ids[entry.mesh] = part.MeshId
			count += 1
		end
	end
end
for _, entries in expected do
	for _, entry in entries do
		if not ids[entry.mesh] then
			table.insert(problems, `{entry.mesh} was not found`)
		end
	end
end
if #problems > 0 then
	print(`Nothing was written. Problems:\n  {table.concat(problems, "\n  ")}`)
	process.exit(1)
end

if merging and fs.isFile(OUTPUT) then
	for name, id in serde.decode("json", fs.readFile(OUTPUT)) do
		if ids[name] == nil then
			ids[name] = id
		end
	end
end
fs.writeFile(OUTPUT, serde.encode("json", ids, true))
print(`Wrote {count} mesh ids to {OUTPUT}`)
