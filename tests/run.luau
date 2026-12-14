--[[
	Runs every tests/**/*.spec.luau file outside Roblox.

	Usage: lune run tests/run
	These specs cover engine-independent logic and the built place file. They do not
	replace playtesting in Roblox Studio.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local TESTS_DIRECTORY = "tests"

local specPaths: { string } = {}
for _, directory in fs.readDir(TESTS_DIRECTORY) do
	local directoryPath = `{TESTS_DIRECTORY}/{directory}`
	if fs.isDir(directoryPath) then
		for _, file in fs.readDir(directoryPath) do
			if string.match(file, "%.spec%.luau$") then
				table.insert(specPaths, `{directory}/{string.gsub(file, "%.luau$", "")}`)
			end
		end
	end
end
table.sort(specPaths)

local passed, failed = 0, 0
for _, path in specPaths do
	print(path)
	local spec = (require)(`./{path}`) :: any
	for _, test in spec do
		local succeeded, problem = pcall(test.run)
		if succeeded then
			passed += 1
			print(`  ok    {test.name}`)
		else
			failed += 1
			print(`  FAIL  {test.name}\n        {problem}`)
		end
	end
end

print(`\n{passed} passed, {failed} failed`)
if failed > 0 or passed == 0 then
	process.exit(1)
end
