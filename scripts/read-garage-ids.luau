--[[
	Records the ids of the garage's meshes after they were imported in Studio.

	Usage: lune run scripts/read-garage-ids new    makes the empty place to import into
	       lune run scripts/read-garage-ids        reads that place once it is saved
	The place is build/garage-import.rbxl, and the ids go to art/garage/mesh-ids.json. Nothing is
	written unless every mesh in art/garage/assets.json was found, once, at the size it was exported, or
	was already recorded there in its current shape.
	Steps: docs/BLENDER_WORKFLOW.md, "Uploading to Roblox".
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local GarageMeshIds = require("./models/GarageMeshIds")

local PLACE = "build/garage-import.rbxl"
local ASSETS = "art/garage/assets.json"
local OUTPUT = "art/garage/mesh-ids.json"

if process.args[1] == "new" then
	if fs.isFile(PLACE) then
		print(`{PLACE} already exists, and may hold an import. Delete it first to start again.`)
		process.exit(1)
	end
	fs.writeDir("build")
	local place: any = roblox.Instance.new("DataModel")
	place:GetService("Workspace")
	fs.writeFile(PLACE, roblox.serializePlace(place))
	print(`Made {PLACE}`)
	process.exit(0)
end

if not fs.isFile(PLACE) then
	print(`There is no {PLACE}. Run this with "new", then import and save in Studio.`)
	process.exit(1)
end
local place: any = roblox.deserializePlace(fs.readFile(PLACE))
local assets = serde.decode("json", fs.readFile(ASSETS))
-- Meshes already uploaded in their current shape keep their ids: the import needs only new.glb's.
local uploaded = if fs.isFile(OUTPUT) then serde.decode("json", fs.readFile(OUTPUT)) else {}
local result = GarageMeshIds.collect(place:GetService("Workspace"), assets, uploaded)
if #result.problems > 0 then
	print(`Nothing was written. Problems:\n  {table.concat(result.problems, "\n  ")}`)
	process.exit(1)
end
fs.writeFile(OUTPUT, serde.encode("json", result.ids, true) .. "\n")
local count = 0
for _ in result.ids do
	count += 1
end
print(`Wrote {count} mesh ids to {OUTPUT}`)
