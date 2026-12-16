--[[
	Starts the play sessions of `lune run scripts/studio-test`. That script installs this plugin before
	it opens Studio and removes it afterwards.

	It does nothing in any other place: only a place built by that script has the StudioTest attribute.
]]

local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local request = Workspace:GetAttribute("StudioTest")
if type(request) ~= "string" or not RunService:IsEdit() or RunService:IsRunning() then
	return
end
local StudioTestService = game:GetService("StudioTestService") :: any
local plan = HttpService:JSONDecode(request)

local function say(message: { [string]: any })
	message.run = plan.run
	print(`[StudioTest] {HttpService:JSONEncode(message)}`)
end

-- Studio needs a moment after opening before it can start playing.
task.wait(4)
for _, session in plan.sessions do
	say({ kind = "session", name = session.name, players = session.players })
	local succeeded, result = pcall(function()
		if session.players == 1 then
			return StudioTestService:ExecutePlayModeAsync(session)
		end
		return StudioTestService:ExecuteMultiplayerTestAsync(session.players, session)
	end)
	if not succeeded or result ~= "done" then
		say({ kind = "problem", name = session.name, text = tostring(result) })
	end
	task.wait(3)
end
say({ kind = "end" })
