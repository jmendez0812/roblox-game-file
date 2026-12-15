--[[
	Builds the whole game into one place file and checks that it is complete.

	Usage: lune run scripts/build-place
	Or double-click build-place.cmd. It writes build/place.rbxl, to open in Roblox Studio.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PlaceCheck = require("./place/PlaceCheck")
local PlaytestConfig = require("../src/shared/Config/PlaytestConfig")

local PLACE_PATH = "build/place.rbxl"

if not fs.isDir("build") then
	fs.writeDir("build")
end
local build = process.exec("rojo", { "build", "-o", PLACE_PATH })
if not build.ok then
	print(`Rojo could not build the place. Close it in Studio if it is open.\n{build.stderr}`)
	process.exit(1)
end

local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
local problems = PlaceCheck.check(game)
if #problems > 0 then
	print(`{PLACE_PATH} is not ready:\n  {table.concat(problems, "\n  ")}`)
	process.exit(1)
end

local garage: any = game:GetService("Workspace"):FindFirstChild("Garage")
print(`Ready: {PLACE_PATH}`)
print(`  Lobby: {garage:GetAttribute("GarageSource")}, {#garage.Bays:GetChildren()} car bays`)
print(`  Every car unlocked: {if PlaytestConfig.unlockAllVehicles then "yes (playtest)" else "no"}`)
