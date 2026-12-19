--[[
	Regenerates the models that are built from code, described in scripts/blockouts.

	Usage: lune run scripts/build-blockouts [--replace-mesh] [--no-skins]
	This overwrites the files listed below. Cars and parts come from Blender instead: see
	scripts/build-models.luau.

	A lobby saved from Studio with its Blender meshes is left alone, unless --replace-mesh is given.
	--no-skins builds the lobby without the detailed models from art/garage: the old look.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local GarageSkins = require("./blockouts/GarageSkins")
local buildLobby = require("./blockouts/GarageLobby")
local skins = table.find(process.args, "--no-skins") == nil

-- The lobby's tiling materials, for MaterialService. Empty without skins or uploaded maps.
local function buildMaterials(): any
	local folder = if skins then GarageSkins.materials(GarageSkins.load()) else nil
	if not folder then
		folder = roblox.Instance.new("Folder")
		folder.Name = "GarageMaterials"
	end
	return folder
end

local outputs = {
	-- The studio the drive tests use. The game itself uses the lobby.
	["world/Garage.rbxm"] = require("./blockouts/Garage"),
	["world/GarageLobby.rbxm"] = function()
		return buildLobby({ skins = skins })
	end,
	["world/GarageMaterials.rbxm"] = buildMaterials,
	["world/Showroom.rbxm"] = require("./blockouts/Showroom"),
	["world/TestTrack.rbxm"] = require("./blockouts/TestTrack"),
}

local function isMesh(path: string): boolean
	if not fs.isFile(path) then
		return false
	end
	local model = roblox.deserializeModel(fs.readFile(path))[1]
	return model ~= nil and model:GetAttribute("GarageSource") == "Mesh"
end

local replacesMesh = table.find(process.args, "--replace-mesh") ~= nil
for path, build in outputs do
	if isMesh(path) and not replacesMesh then
		print(`Kept {path}: it holds imported meshes. Use --replace-mesh to overwrite it`)
		continue
	end
	fs.writeFile(path, roblox.serializeModel({ build() }))
	print(`Wrote {path}`)
end
