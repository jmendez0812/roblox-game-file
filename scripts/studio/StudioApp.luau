--[[
	Opens a place in Roblox Studio, reads what it prints, and closes it again. Windows only.

	It only ever closes the Studio it opened and the windows that one started, never another Studio
	the user has open.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

export type App = {
	-- Every "[StudioTest]" line printed since the last call.
	read: () -> { string },
	isOpen: () -> boolean,
	-- Makes its window the active one, unless somebody is using the PC.
	activate: () -> (),
	close: () -> (),
}

local MARK = "[StudioTest] "

-- Studio runs slowly unless its window is the active one. Taking the keyboard from somebody who is
-- typing would be worse, so this waits until nobody has touched the PC for a while.
local IDLE_SECONDS = 20
local ACTIVATE = [[
Add-Type 'using System; using System.Runtime.InteropServices; public class Idle {
[StructLayout(LayoutKind.Sequential)] struct Info { public uint size; public uint time; }
[DllImport("user32.dll")] static extern bool GetLastInputInfo(ref Info info);
public static double Seconds() { var i = new Info(); i.size = 8; GetLastInputInfo(ref i);
return unchecked((uint)Environment.TickCount - i.time) / 1000.0; } }'
if ([Idle]::Seconds() -ge %d) { [void](New-Object -ComObject WScript.Shell).AppActivate(%s) }
]]

local StudioApp = {}

local function localFolder(): string
	local folder = process.env.LOCALAPPDATA
	assert(
		process.os == "windows" and folder,
		"The Studio tests need Roblox Studio on Windows. Nothing was tested."
	)
	return `{folder}\\Roblox`
end

local function powershell(command: string): string
	local result = process.exec("powershell", { "-NoProfile", "-Command", command })
	return (string.gsub(result.stdout, "%s+$", ""))
end

local function quote(text: string): string
	return `'{string.gsub(text, "'", "''")}'`
end

function StudioApp.find(): string
	local versions = `{localFolder()}\\Versions`
	if fs.isDir(versions) then
		for _, name in fs.readDir(versions) do
			local path = `{versions}\\{name}\\RobloxStudioBeta.exe`
			if fs.isFile(path) then
				return path
			end
		end
	end
	error("Roblox Studio is not installed. Nothing was tested.", 0)
end

-- Where Studio looks for a user's own plugins.
function StudioApp.pluginPath(name: string): string
	local folder = `{localFolder()}\\Plugins`
	if not fs.isDir(folder) then
		fs.writeDir(folder)
	end
	return `{folder}\\{name}`
end

-- The ids of the Studio with `id` and of everything it started that is still open.
local function family(id: string): string
	return powershell(
		`$all = Get-CimInstance Win32_Process -Filter "Name='RobloxStudioBeta.exe'"; `
			.. `$ids = @({id}); `
			.. "do { $count = $ids.Count; $ids += @($all | Where-Object "
			.. "{ $ids -contains $_.ParentProcessId -and $ids -notcontains $_.ProcessId } | "
			.. "ForEach-Object ProcessId) } while ($ids.Count -gt $count); "
			.. "($all | Where-Object { $ids -contains $_.ProcessId } | ForEach-Object ProcessId) -join ','"
	)
end

-- `run` marks the lines to read: other Studio windows write their logs to the same folder.
function StudioApp.open(placePath: string, run: string): App
	local logs = `{localFolder()}\\logs`
	local old: { [string]: boolean } = {}
	for _, name in fs.readDir(logs) do
		old[name] = true
	end
	local id = powershell(
		`(Start-Process {quote(StudioApp.find())} -WindowStyle Hidden -ArgumentList {quote(
			`"{placePath}"`
		)} -PassThru).Id`
	)
	assert(tonumber(id), "Roblox Studio did not start. Nothing was tested.")

	-- How many lines of each log were read. Every player of a multiplayer test writes their own.
	local seen: { [string]: number } = {}
	return {
		read = function()
			local lines: { string } = {}
			for _, name in fs.readDir(logs) do
				if old[name] or not string.find(name, "Studio", 1, true) then
					continue
				end
				local succeeded, text = pcall(fs.readFile, `{logs}\\{name}`)
				if not succeeded then
					continue
				end
				local count = 0
				-- Without the last line, which may be half written.
				for line in string.gmatch(text, "([^\n]*)\n") do
					local _, last = string.find(line, MARK, 1, true)
					if last and string.find(line, run, 1, true) then
						count += 1
						if count > (seen[name] or 0) then
							table.insert(
								lines,
								(string.gsub(string.sub(line, last + 1), "\r$", ""))
							)
						end
					end
				end
				seen[name] = math.max(seen[name] or 0, count)
			end
			return lines
		end,
		isOpen = function()
			return family(id) ~= ""
		end,
		activate = function()
			powershell(string.format(ACTIVATE, IDLE_SECONDS, id))
		end,
		close = function()
			local ids = family(id)
			if ids ~= "" then
				powershell(`Stop-Process -Force -ErrorAction SilentlyContinue -Id {ids}`)
			end
		end,
	}
end

return StudioApp
