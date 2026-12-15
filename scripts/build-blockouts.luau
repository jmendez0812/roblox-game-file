--[[
	Regenerates the models that are built from code, described in scripts/blockouts.

	Usage: lune run scripts/build-blockouts
	This overwrites the files listed below. Cars and parts come from Blender instead: see
	scripts/build-models.luau.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local outputs = {
	["world/Garage.rbxm"] = require("./blockouts/Garage"),
	["world/TestTrack.rbxm"] = require("./blockouts/TestTrack"),
}

for path, build in outputs do
	fs.writeFile(path, roblox.serializeModel({ build() }))
	print(`Wrote {path}`)
end
