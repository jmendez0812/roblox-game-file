--[[
	Builds the vehicle and part models from the Blender export.

	Usage: lune run scripts/build-models [manifest] [mesh ids] [assets folder] [texture ids]
	By default it reads art/export/manifest.json and art/mesh-ids.json and writes to assets.
	mesh-ids.json holds the ids from Studio's importer: { "<mesh name>": "rbxassetid://123" }.
	The cyber cars: lune run scripts/build-models art/export/cars_manifest.json
	texture-ids.json (default art/texture-ids.json) holds the ids of their baked maps. A mesh
	whose maps have no ids yet is built with its plain material instead.

	Nothing is written unless every asset is usable. Models the manifest does not mention are
	left as they are.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local ModelAssembler = require("./models/ModelAssembler")

local manifestPath = process.args[1] or "art/export/manifest.json"
local meshIdsPath = process.args[2] or "art/mesh-ids.json"
local assetsPath = process.args[3] or "assets"
local textureIdsPath = process.args[4] or "art/texture-ids.json"

local function readJson(path: string, hint: string): any
	if not fs.isFile(path) then
		print(`{path} does not exist. {hint}`)
		process.exit(1)
	end
	return serde.decode("json", fs.readFile(path))
end

local manifest = readJson(manifestPath, "Run art/build.py in Blender first.")
local meshIds = readJson(meshIdsPath, "Import art/export/models.glb in Studio and record the ids.")

local textureIds = if fs.isFile(textureIdsPath)
	then serde.decode("json", fs.readFile(textureIdsPath))
	else {}

local result = ModelAssembler.assemble(manifest, meshIds, textureIds)
if #result.problems > 0 then
	print(`Nothing was written. Problems:\n  {table.concat(result.problems, "\n  ")}`)
	process.exit(1)
end

for _, folder in { "Vehicles", "Parts" } do
	fs.writeDir(`{assetsPath}/{folder}`)
end
for path, model in result.models do
	fs.writeFile(`{assetsPath}/{path}`, roblox.serializeModel({ model }))
	print(`Wrote {assetsPath}/{path}`)
end
if #result.untextured > 0 then
	print(`No texture ids yet, so built untextured: {table.concat(result.untextured, ", ")}`)
end
if #result.unused > 0 then
	print(`Not in PartConfig, so the game will not use: {table.concat(result.unused, ", ")}`)
end
