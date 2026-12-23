--[[
	Builds the copies of the game that the Studio tests run in: the real project plus the test
	scripts. Nothing here touches the game's own project or its place file.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local FOLDER = "build/studio-test"
-- From FOLDER back to the repository.
local ROOT = "../../"
local CONFIG = "Config/DevToolsConfig.luau"

-- What each copy changes in DevToolsConfig.
local CHANGES: { [string]: { from: string, to: string } } = {
	driving = { from = "enabled = false", to = "enabled = true" },
	disabled = { from = "EnableDevToolkit = true", to = "EnableDevToolkit = false" },
	broken = { from = "samplesPerSecond = 8", to = "samplesPerSecond = -8" },
}

local TestPlace = {}

local function rojo(project: any, name: string, output: string)
	local path = `{FOLDER}/{name}.project.json`
	fs.writeFile(path, serde.encode("json", project, true))
	local result = process.exec("rojo", { "build", path, "-o", output })
	assert(result.ok, `Rojo could not build {output}:\n{result.stderr}`)
end

local function movePaths(node: any)
	for key, value in node do
		if key == "$path" then
			node[key] = ROOT .. value
		elseif type(value) == "table" and key ~= "$properties" then
			movePaths(value)
		end
	end
end

function TestPlace.prepare()
	if not fs.isDir("build") then
		fs.writeDir("build")
	end
	if not fs.isDir(FOLDER) then
		fs.writeDir(FOLDER)
	end
end

function TestPlace.plugin(output: string)
	rojo({
		name = "StudioTestPlugin",
		tree = { ["$path"] = `{ROOT}tests/StudioTests/Plugin/StudioTestPlugin.server.luau` },
	}, "plugin", output)
end

-- Builds a copy called `name` and returns its full path. `request` is what the plugin should run, or
-- nil for a place to open by hand.
function TestPlace.build(name: string, change: string?, request: any?): string
	local project = serde.decode("json", fs.readFile("default.project.json"))
	local tree = project.tree
	movePaths(tree)
	tree.ServerScriptService.StudioTests = { ["$path"] = `{ROOT}tests/StudioTests/Server` }
	tree.StarterPlayer.StarterPlayerScripts.StudioTestAgent =
		{ ["$path"] = `{ROOT}tests/StudioTests/Agent` }
	if request then
		tree.Workspace["$attributes"] = { StudioTest = serde.encode("json", request) }
	end
	if
		change
		and not (change == "driving" and require("../../src/shared/Config/DrivingConfig").enabled)
	then
		local shared = `{FOLDER}/{name}-shared`
		if fs.isDir(shared) then
			fs.removeDir(shared)
		end
		fs.copy("src/shared", shared)
		local edit = CHANGES[change]
		local config = if change == "driving" then "Config/DrivingConfig.luau" else CONFIG
		local source = fs.readFile(`{shared}/{config}`)
		local first, last = string.find(source, edit.from, 1, true)
		assert(first and last, `{config} has no "{edit.from}" to change for the "{change}" tests`)
		fs.writeFile(
			`{shared}/{config}`,
			string.sub(source, 1, first - 1) .. edit.to .. string.sub(source, last + 1)
		)
		tree.ReplicatedStorage.Shared["$path"] = `{name}-shared`
	end
	local output = `{FOLDER}/{name}.rbxl`
	rojo(project, name, output)
	return (string.gsub(`{process.cwd}/{output}`, "[/\\]+", "\\"))
end

return TestPlace
