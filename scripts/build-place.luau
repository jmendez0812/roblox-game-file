--[[
	Builds the whole game into one place file and checks that it is complete.

	Usage: lune run scripts/build-place
	Or double-click build-place.cmd. It writes build/place.rbxl, to open in Roblox Studio. The place
	that was there is kept in build/backups, and stays in use when the new one is not complete.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PlaceCheck = require("./place/PlaceCheck")
local PlaytestConfig = require("../src/shared/Config/PlaytestConfig")

local PLACE_PATH = "build/place.rbxl"
local NEW_PATH = "build/place.new.rbxl"
local BACKUPS = "build/backups"

if not fs.isDir("build") then
	fs.writeDir("build")
end
local build = process.exec("rojo", { "build", "-o", NEW_PATH })
if not build.ok then
	print(`Rojo could not build the place.\n{build.stderr}`)
	process.exit(1)
end

local game = roblox.deserializePlace(fs.readFile(NEW_PATH))
local problems = PlaceCheck.check(game)
if #problems > 0 then
	print(`The new place is not ready:\n  {table.concat(problems, "\n  ")}`)
	print(`{PLACE_PATH} was left as it was. Look at {NEW_PATH}.`)
	process.exit(1)
end

if fs.isFile(PLACE_PATH) then
	if not fs.isDir(BACKUPS) then
		fs.writeDir(BACKUPS)
	end
	local backup = `{BACKUPS}/place-{os.date("%Y%m%d-%H%M%S")}.rbxl`
	fs.copy(PLACE_PATH, backup, true)
	print(`Backup of the previous place: {backup}`)
end
local isMoved, problem = pcall(fs.move, NEW_PATH, PLACE_PATH, true)
if not isMoved then
	print(`Could not replace {PLACE_PATH}. Close it in Studio and try again.\n{problem}`)
	process.exit(1)
end

local garage: any = game:GetService("Workspace"):FindFirstChild("Garage")
print(`Ready: {PLACE_PATH}`)
print(`  Lobby: {garage:GetAttribute("GarageSource")}, {#garage.Bays:GetChildren()} car bays`)
print(`  Every car unlocked: {if PlaytestConfig.unlockAllVehicles then "yes (playtest)" else "no"}`)
