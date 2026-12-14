--[[
	Regenerates the blockout models from their descriptions in scripts/blockouts.

	Usage: lune run scripts/build-blockouts
	This overwrites the files listed below and one file per entry in blockouts/Parts. Remove
	an entry once its model has been replaced by finished art, or that art will be lost.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local outputs = {
	["assets/Vehicles/tuner_coupe_01.rbxm"] = require("./blockouts/TunerCoupe"),
	["world/Garage.rbxm"] = require("./blockouts/Garage"),
}
for id, build in require("./blockouts/Parts") do
	outputs[`assets/Parts/{id}.rbxm`] = build
end

fs.writeDir("assets/Parts")
for path, build in outputs do
	fs.writeFile(path, roblox.serializeModel({ build() }))
	print(`Wrote {path}`)
end
