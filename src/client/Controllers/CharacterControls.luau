--[[
	Turns the player's normal walking controls off while something else uses the same keys.
]]

local Players = game:GetService("Players")

local controls: any = nil

local CharacterControls = {}

local function get(): any
	if not controls then
		local scripts = Players.LocalPlayer:WaitForChild("PlayerScripts")
		controls = (require)(scripts:WaitForChild("PlayerModule") :: any):GetControls()
	end
	return controls
end

function CharacterControls.setEnabled(enabled: boolean)
	if enabled then
		get():Enable()
	else
		get():Disable()
	end
end

return CharacterControls
