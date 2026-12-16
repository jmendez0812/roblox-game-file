--[[
	Looks for mistakes in the repository's text that no compiler reports: secrets, dangerous server
	code, remotes without documentation. It uses no Lune libraries, so tests/ScriptTests can check it.
]]

export type File = { path: string, text: string }

-- Name of the kind of secret, and what one looks like.
local SECRETS: { { name: string, pattern: string } } = {
	{ name = "a Discord webhook address", pattern = "discord%a*%.com/api/webhooks/%d+/[%w_%-]+" },
	{ name = "a Slack webhook address", pattern = "hooks%.slack%.com/services/%w+/%w+" },
	{ name = "a Roblox login cookie", pattern = "_|WARNING:%-DO%-NOT%-SHARE" },
	{ name = "a GitHub token", pattern = "gh[pousr]_%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w" },
	{ name = "a GitHub token", pattern = "github_pat_%w%w%w%w%w%w%w%w%w%w" },
	{ name = "an AWS key", pattern = "AKIA%u%d?%u?%w%w%w%w%w%w%w%w%w%w%w%w%w" },
	{ name = "a private key", pattern = "%-%-%-%-%-BEGIN [%u ]*PRIVATE KEY" },
}
-- What the game's own code must never do.
local FORBIDDEN: { { name: string, pattern: string } } = {
	{ name = "runs code from text (loadstring)", pattern = "loadstring%s*%(" },
	{ name = "waits for a client (InvokeClient)", pattern = ":InvokeClient%s*%(" },
	{ name = "changes an environment (setfenv)", pattern = "setfenv%s*%(" },
}

local ProjectScan = {}

local function lineOf(text: string, position: number): number
	local _, count = string.gsub(string.sub(text, 1, position), "\n", "")
	return count + 1
end

local function search(
	file: File,
	rules: { { name: string, pattern: string } },
	problems: { string }
)
	for _, rule in rules do
		local position = string.find(file.text, rule.pattern)
		if position then
			-- Without the text itself: this output may be shared.
			table.insert(problems, `{file.path}:{lineOf(file.text, position)} has {rule.name}`)
		end
	end
end

function ProjectScan.secrets(files: { File }): { string }
	local problems: { string } = {}
	for _, file in files do
		search(file, SECRETS, problems)
	end
	return problems
end

function ProjectScan.conflicts(files: { File }): { string }
	local problems: { string } = {}
	for _, file in files do
		local position = string.find(`\n{file.text}`, "\n<<<<<<< ", 1, true)
		if position then
			table.insert(problems, `{file.path}:{lineOf(file.text, position)} has a merge conflict`)
		end
	end
	return problems
end

-- Only for files of the game itself.
function ProjectScan.forbidden(files: { File }): { string }
	local problems: { string } = {}
	for _, file in files do
		if string.match(file.path, "^src/") then
			search(file, FORBIDDEN, problems)
		end
	end
	return problems
end

-- Every remote must be bound on the server and described in the security document.
function ProjectScan.remotes(names: { string }, files: { File }, document: string): { string }
	local problems: { string } = {}
	for _, name in names do
		local isBound = false
		for _, file in files do
			if string.match(file.path, "^src/server/") then
				isBound = isBound or string.find(file.text, `"{name}"`, 1, true) ~= nil
			end
		end
		if not isBound then
			table.insert(problems, `the remote {name} has no handler in src/server`)
		end
		if not string.find(document, name, 1, true) then
			table.insert(problems, `docs/NETWORKING_SECURITY.md does not describe {name}`)
		end
	end
	return problems
end

return ProjectScan
