--[[
	Copies one thing made in Studio out of a saved place, into a model file that Git can keep.

	Usage: lune run scripts/save-from-studio <path in the place> <file.rbxm> [place.rbxl]
	For example: lune run scripts/save-from-studio Workspace.TrackProps world/TrackProps.rbxm
	Save the place in Studio first (File > Save). The place is build/place.rbxl unless another is named.

	It refuses models that contain scripts. Code belongs in src, and scripts in a model from the
	Creator Store are the usual way that malicious code gets into a game.
	Docs: docs/DEVELOPMENT_WORKFLOW.md, "Keep something made in Studio".
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local path, output = process.args[1], process.args[2]
local placePath = process.args[3] or "build/place.rbxl"

local function stop(message: string): never
	print(message)
	return process.exit(1)
end

if not path or not output or not string.find(output, "%.rbxm$") then
	stop("Usage: lune run scripts/save-from-studio <path in the place> <file.rbxm> [place.rbxl]")
end
if not fs.isFile(placePath) then
	stop(`There is no place at {placePath}. Save it in Studio first.`)
end

local found: any = roblox.deserializePlace(fs.readFile(placePath))
local names = string.split(path, ".")
if #names < 2 then
	stop(`{path} is a whole service. Name something inside it, for example Workspace.TrackProps.`)
end
for _, name in names do
	local matches = {}
	for _, child in found:GetChildren() do
		if child.Name == name then
			table.insert(matches, child)
		end
	end
	if #matches ~= 1 then
		local where = if #matches == 0 then "nothing is" else `{#matches} things are`
		stop(`{where} called "{name}" in {found:GetFullName()}. Was the place saved?`)
	end
	found = matches[1]
end

local instances = found:GetDescendants()
table.insert(instances, found)
local scripts = {}
for _, instance in instances do
	if instance:IsA("LuaSourceContainer") then
		table.insert(scripts, instance:GetFullName())
	end
end
if #scripts > 0 then
	stop(
		`Not saved, because it contains scripts. Remove them, or move the code to src:\n  {table.concat(
			scripts,
			"\n  "
		)}`
	)
end

fs.writeFile(output, roblox.serializeModel({ found }))
print(`Saved {path} ({#instances} instances) to {output}`)
print("Map the file in default.project.json, then rebuild the place: lune run scripts/build-place")
