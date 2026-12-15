--[[
	Stands the test track's cones back up after a car has knocked them over.
]]

local Workspace = game:GetService("Workspace")

local CHECK_SECONDS = 2
-- How long a cone lies there, so players can see what they hit.
local RESTORE_SECONDS = 6
local MAX_SHIFT = 1

local TestTrackService = {}

function TestTrackService.start()
	local homes: { [Model]: CFrame } = {}
	for _, cone in Workspace.TestTrack.Cones:GetChildren() do
		homes[cone] = cone:GetPivot()
	end

	task.spawn(function()
		local movedFor: { [Model]: number } = {}
		while true do
			local seconds = task.wait(CHECK_SECONDS)
			for cone, home in homes do
				local root = cone.PrimaryPart
				-- A cone that falls out of the world is destroyed by the engine.
				if not root or not cone:IsDescendantOf(Workspace) then
					homes[cone] = nil
					continue
				end
				local pivot = cone:GetPivot()
				local isMoved = (pivot.Position - home.Position).Magnitude > MAX_SHIFT
					or pivot.UpVector.Y < 0.9
				movedFor[cone] = if isMoved then (movedFor[cone] or 0) + seconds else 0
				if movedFor[cone] >= RESTORE_SECONDS then
					movedFor[cone] = 0
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					cone:PivotTo(home)
				end
			end
		end
	end)
end

return TestTrackService
