--[[
	Finds what blocks a camera's view: walls, floors and ground, but not cars, players or the garage's
	furniture. Lift posts and shelves stand close around parked cars, so a camera that came closer for
	each of them would never stop jumping.
]]

local Workspace = game:GetService("Workspace")

local Constants = require(game:GetService("ReplicatedStorage").Shared.Constants)

-- Enough to look past everything that can stand between a car and the camera.
local MAX_IGNORED = 12
local WORLD_MODELS = { "Garage", "TestTrack" }

local CameraObstacles = {}

-- What to look past when `instance` is in the way, or nil if it really blocks the view.
local function ignoredPart(instance: Instance): Instance?
	local current: Instance? = instance
	while current and current ~= Workspace do
		-- Every piece of the garage's furniture is a model that names its kind.
		if current:GetAttribute("Prop") ~= nil then
			return current
		end
		if current.Parent == Workspace then
			return if table.find(WORLD_MODELS, current.Name) then nil else current
		end
		current = current.Parent
	end
	return instance
end

-- Parameters to pass to `distance`. Make new ones for each session, because they remember what to ignore.
function CameraObstacles.parameters(): RaycastParams
	local parameters = RaycastParams.new()
	parameters.FilterType = Enum.RaycastFilterType.Exclude
	parameters.FilterDescendantsInstances =
		{ Workspace:WaitForChild(Constants.VEHICLES_FOLDER_NAME) }
	return parameters
end

-- How far a ball of `radius` can go from `from` along `offset`, or nil if nothing blocks it.
function CameraObstacles.distance(
	from: Vector3,
	offset: Vector3,
	radius: number,
	parameters: RaycastParams
): number?
	for _ = 1, MAX_IGNORED do
		local hit = Workspace:Spherecast(from, radius, offset, parameters)
		if not hit then
			return nil
		end
		local ignored = ignoredPart(hit.Instance)
		if not ignored then
			return hit.Distance
		end
		parameters:AddToFilter(ignored)
	end
	return nil
end

return CameraObstacles
