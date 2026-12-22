-- Studio's local clients can request fresh packs on replication even for cached
-- materials. Spread the static shop finishes across the first few seconds of play.
if not game:GetService("RunService"):IsStudio() then
	return
end

local Players = game:GetService("Players")
local garage = workspace:FindFirstChild("Garage")
if not garage then
	return
end

local batches: { [string]: { [SurfaceAppearance]: Instance } } = {}
for _, item in garage:GetDescendants() do
	if item:IsA("SurfaceAppearance") and item.Parent then
		local key = item:GetAttribute("FinishSet")
		if type(key) ~= "string" then
			continue
		end
		batches[key] = batches[key] or {}
		batches[key][item] = item.Parent
		item.Parent = nil
	end
end

-- Keep the geometry and collision in place. Only delay the decorative surfaces.
if not next(batches) then
	return
end
garage:SetAttribute("FinishesLoading", true)
if #Players:GetPlayers() == 0 then
	Players.PlayerAdded:Wait()
end
-- A local server can start several seconds before the second Studio window.
-- Allow its initial character and vehicle assets to finish loading first.
local deadline = os.clock() + 18
local readySince: number? = nil
repeat
	task.wait(0.25)
	local ready = true
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("StudioSessionReady") then
			ready = false
			break
		end
	end
	readySince = if ready then readySince or os.clock() else nil
until (readySince and os.clock() - readySince >= 4) or os.clock() >= deadline
for _, batch in batches do
	for surface, mesh in batch do
		if mesh.Parent then
			surface.Parent = mesh
		end
	end
	task.wait(1.2)
end
garage:SetAttribute("FinishesLoading", nil)
