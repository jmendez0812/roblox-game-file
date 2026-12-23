local Players = game:GetService("Players")
local Audio = require("./UI/WorkshopAudio")
local player = Players.LocalPlayer
local function bind(item: Instance)
	if not item:IsA("Model") or item.Name ~= "HydraulicLift" then
		return
	end
	local panel = item:WaitForChild("Console", 8)
	if not panel or not panel:IsA("BasePart") then
		return
	end
	local prompt = panel:WaitForChild("LiftControl", 8)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	local function visibility()
		local mine = item:GetAttribute("OwnerUserId") == player.UserId
			and not player:GetAttribute("MatchId")
		prompt.MaxActivationDistance = if mine then 7 else 0
	end
	item:GetAttributeChangedSignal("OwnerUserId"):Connect(visibility)
	local match = player:GetAttributeChangedSignal("MatchId"):Connect(visibility)
	item.Destroying:Once(function()
		match:Disconnect()
	end)
	visibility()
	Audio.lift(item, panel)
end
local bays = workspace:WaitForChild("Garage"):WaitForChild("Bays")
bays.DescendantAdded:Connect(bind)
for _, item in bays:GetDescendants() do
	task.spawn(bind, item)
end
