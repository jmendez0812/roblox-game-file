--[[
	Runs every automated check. Run this before each commit.

	Usage: lune run scripts/check
	The first run needs internet access to download Roblox API type definitions.
]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")

-- Keep in step with the luau-lsp version in rokit.toml.
local DEFINITIONS_VERSION = "1.70.1"
local DEFINITIONS_URL =
	`https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/{DEFINITIONS_VERSION}/scripts/globalTypes.d.luau`
local DEFINITIONS_PATH = `.cache/globalTypes-{DEFINITIONS_VERSION}.d.luau`

local function ensureDirectory(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end

ensureDirectory("build")
ensureDirectory(".cache")

if not fs.isFile(DEFINITIONS_PATH) then
	print("Downloading Roblox type definitions...")
	local response = net.request(DEFINITIONS_URL)
	assert(response.ok, `Download failed: {response.statusCode} {response.statusMessage}`)
	fs.writeFile(DEFINITIONS_PATH, response.body)
end

local steps = {
	{ name = "Format", program = "stylua", args = { "--check", "src", "tests", "scripts" } },
	{ name = "Lint", program = "selene", args = { "src", "tests", "scripts" } },
	{ name = "Build", program = "rojo", args = { "build", "-o", "build/AutomotiveShowdown.rbxl" } },
	{ name = "Sourcemap", program = "rojo", args = { "sourcemap", "-o", "sourcemap.json" } },
	{
		name = "Type check",
		program = "luau-lsp",
		args = {
			"analyze",
			"--sourcemap=sourcemap.json",
			`--definitions=@roblox={DEFINITIONS_PATH}`,
			"--base-luaurc=.luaurc",
			"src",
		},
	},
	{ name = "Tests", program = "lune", args = { "run", "tests/run" } },
}

local failures: { string } = {}
for _, step in steps do
	local result = process.exec(step.program, step.args)
	print(`{if result.ok then "PASS" else "FAIL"}  {step.name}`)
	if not result.ok then
		table.insert(failures, step.name)
		print(result.stdout)
		print(result.stderr)
	end
end

if #failures > 0 then
	print(`\nFailed: {table.concat(failures, ", ")}`)
	process.exit(1)
end
print("\nAll checks passed")
