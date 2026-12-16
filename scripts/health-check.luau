--[[
	Checks the whole project with one command. Run it before opening a pull request.

	Usage: lune run scripts/health-check [quick]
	  quick   leaves out the garage's Python checks

	It ends by naming what it could not check. It does not play the game: that is
	`lune run scripts/studio-test`, whose last report it mentions.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PlaceCheck = require("./place/PlaceCheck")
local ProjectScan = require("./health/ProjectScan")
local RemoteDefinitions = require("../src/shared/Network/RemoteDefinitions")

local TEXT = { "luau", "lua", "md", "json", "toml", "yml", "yaml", "py", "sh", "cmd", "txt" }
local PLACE_PATH = "build/health-check.rbxl"
local REPORT_PATH = "build/studio-test/report.md"

local isQuick = process.args[1] == "quick"
local failed, left = 0, {}

if not fs.isDir("build") then
	fs.writeDir("build")
end

local function report(name: string, problems: { string })
	print(`{if #problems == 0 then "PASS" else "FAIL"}  {name}`)
	for _, problem in problems do
		print(`        {problem}`)
	end
	failed += if #problems > 0 then 1 else 0
end

local function run(name: string, program: string, arguments: { string }, env: any?)
	local result = process.exec(program, arguments, { env = env })
	report(name, if result.ok then {} else { result.stdout .. result.stderr })
end

-- Everything Git knows about or would add, so a secret is found before it is committed.
local listed = process.exec("git", { "ls-files", "-co", "--exclude-standard" })
assert(listed.ok, `Git could not list the files: {listed.stderr}`)
local files: { ProjectScan.File } = {}
for path in string.gmatch(listed.stdout, "[^\r\n]+") do
	local extension = string.match(path, "%.(%w+)$")
	if extension and table.find(TEXT, extension) and fs.isFile(path) then
		table.insert(files, { path = path, text = fs.readFile(path) })
	end
end
report(`No secrets in {#files} files`, ProjectScan.secrets(files))
report("No merge conflicts", ProjectScan.conflicts(files))
report("No dangerous calls in the game's code", ProjectScan.forbidden(files))

local names: { string } = {}
for name in RemoteDefinitions :: any do
	table.insert(names, name)
end
report(
	`{#names} remotes are bound and documented`,
	ProjectScan.remotes(names, files, fs.readFile("docs/NETWORKING_SECURITY.md"))
)
run("Settings, format, lint, types and tests", "lune", { "run", "scripts/check" })

local built = process.exec("rojo", { "build", "-o", PLACE_PATH })
if built.ok then
	report(
		"The place is complete and every car fits",
		PlaceCheck.check(roblox.deserializePlace(fs.readFile(PLACE_PATH)))
	)
	fs.removeFile(PLACE_PATH)
else
	report("The place builds", { built.stderr })
end

local python: string? = nil
if not isQuick then
	for _, name in { "python", "python3", "py" } do
		local found, result = pcall(process.exec, name, { "--version" })
		if found and result.ok then
			python = name
			break
		end
	end
end
if python then
	local env = { PYTHONUTF8 = "1" }
	run("The garage's plan is valid", python, { "tools/validate.py" }, env)
	if process.os == "windows" then
		-- The generator rounds some numbers differently here, so every file would look out of date.
		table.insert(
			left,
			"whether the garage's generated files are up to date, which GitHub checks"
		)
	else
		run(
			"The garage's files are up to date",
			python,
			{ "tools/export_roblox_layout.py", "--check" },
			env
		)
	end
else
	table.insert(left, "the garage's plan (python tools/validate.py and --check of its export)")
end

if fs.isFile(REPORT_PATH) then
	local text = fs.readFile(REPORT_PATH)
	local version, result =
		string.match(text, "Version: ([^\n]+)"), string.match(text, "Result: ([^\n]+)")
	table.insert(left, `the game in Studio; its last run was {result} at version {version}`)
else
	table.insert(
		left,
		"the game in Studio, which was not tested here: lune run scripts/studio-test"
	)
end

print(`\nNot checked: {table.concat(left, "; ")}`)
if failed > 0 then
	print(`{failed} check(s) failed`)
	process.exit(1)
end
print("The project is healthy")
