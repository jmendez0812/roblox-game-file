--[[
	Lets low cars climb the garage's lifts, dyno and alignment rack.

	Wheels are raycasts, so they roll up a ramp. A car's nose reaches past its front wheels, so on a
	steep ramp the nose of a low car arrives first and stops it. Car bodies therefore pass through
	these low surfaces, and the wheels hold the car above them. Posts still stop a car.
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DrivingConfig = require(ReplicatedStorage.Shared.Config.DrivingConfig)

local SURFACE_GROUP = "DriveSurface"
local BODY_GROUP = "VehicleBody"

local DriveSurfaces = {}

-- Marks the part of a car that collides.
function DriveSurfaces.addBody(body: BasePart)
	body.CollisionGroup = BODY_GROUP
end

-- Call once, before any car exists.
function DriveSurfaces.start()
	PhysicsService:RegisterCollisionGroup(SURFACE_GROUP)
	PhysicsService:RegisterCollisionGroup(BODY_GROUP)
	PhysicsService:CollisionGroupSetCollidable(SURFACE_GROUP, BODY_GROUP, false)

	for _, model in Workspace.Garage:GetDescendants() do
		local prop = model:GetAttribute("Prop")
		if not model:IsA("Model") or not table.find(DrivingConfig.driveOnProps, prop) then
			continue
		end
		local highest = model:GetPivot().Position.Y + DrivingConfig.driveOnHeight
		for _, part in model:GetDescendants() do
			if
				part:IsA("BasePart")
				and part.CanCollide
				and part.Position.Y + part.Size.Y / 2 <= highest
			then
				part.CollisionGroup = SURFACE_GROUP
			end
		end
	end
end

return DriveSurfaces
