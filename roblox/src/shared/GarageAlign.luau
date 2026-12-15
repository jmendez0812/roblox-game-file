--!strict
--[[
	GarageAlign — line the garage up with your existing track.

	Convention: a garage Model's pivot (WorldPivot) == the garage origin
	(centre of the lobby at floor level). GarageBlockout.build() sets that
	for you; for a model imported from the .glb call setPivotFromRoot() first.

	1. In your track place, add an anchored Part named "GarageLink" on the
	   road where the garage exit road should join the track:
	     - its BOTTOM face sitting on the road surface, centred on the road,
	     - its FRONT face (LookVector) pointing the way cars should drive
	       AWAY from the garage.
	2. Command bar:
	     local G = game.ReplicatedStorage.Garage
	     local garage = workspace.GarageBlockout_Stage1          -- or your imported model
	     -- require(G.GarageAlign).setPivotFromRoot(garage)      -- imported .glb only
	     require(G.GarageAlign).alignToTrack(garage, workspace.GarageLink)

	The garage is kept level (only the target's yaw is used).
]]

local Layout = require(script.Parent.GarageLayout)

local GarageAlign = {}

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

-- Anchor CFrame relative to the garage origin (e.g. "TrackLink", "PlayerSpawn").
function GarageAlign.anchorCFrame(anchorName: string): CFrame
	local a = Layout.anchors[anchorName]
	assert(a, "Unknown garage anchor: " .. anchorName)
	local pos = v3(a.position)
	return CFrame.lookAt(pos, pos + v3(a.forward))
end

-- World CFrame of an anchor for a garage model whose pivot is the garage origin.
function GarageAlign.anchorWorldCFrame(model: Model, anchorName: string): CFrame
	return model:GetPivot() * GarageAlign.anchorCFrame(anchorName)
end

-- Imported .glb models: set WorldPivot to the garage origin using the ROOT_Pivot
-- nub that the Blender export buries in the lobby floor slab.
function GarageAlign.setPivotFromRoot(model: Model): CFrame
	local root = model:FindFirstChild("ROOT_Pivot", true)
	assert(root and root:IsA("BasePart"), "ROOT_Pivot not found in " .. model:GetFullName())
	local originCF = root.CFrame * CFrame.new(v3(Layout.pivotOffset))
	model.WorldPivot = originCF
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	return originCF
end

-- Move `model` so its TrackLink anchor lands on `target`.
-- target: a BasePart (bottom-centre is used) or a CFrame on the road surface.
function GarageAlign.alignToTrack(model: Model, target: BasePart | CFrame, anchorName: string?): CFrame
	local targetCF: CFrame
	if typeof(target) == "CFrame" then
		targetCF = target
	else
		local part = target :: BasePart
		targetCF = part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
	end
	local look = targetCF.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	assert(flat.Magnitude > 1e-3, "GarageLink must not face straight up/down")
	local level = CFrame.lookAt(targetCF.Position, targetCF.Position + flat.Unit)
	local pivot = level * GarageAlign.anchorCFrame(anchorName or "TrackLink"):Inverse()
	model:PivotTo(pivot)
	return pivot
end

return GarageAlign
