--[[
	Gives a spawned vehicle what it needs to be driven: weight, a driver's seat and a prompt to
	get in. Nothing here depends on the fitted parts, so every build drives the same.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DriveSurfaces = require("./DriveSurfaces")
local Types = require(ReplicatedStorage.Shared.Types)

export type Chassis = {
	root: BasePart,
	seat: Seat,
	prompt: ProximityPrompt,
	headlight: SpotLight,
}

-- The weight is one hidden block. Its shape sets how readily the car turns and rolls, and its
-- position sets the center of mass.
local BALLAST_LENGTH = 12
local MIN_DENSITY = 0.01
-- Low, so a scrape slides along a wall instead of spinning the car.
local BODY_FRICTION = 0.15
local BODY_BOUNCE = 0.1
local SEAT_HEIGHT = 1.2
local HEADLIGHT_HEIGHT = 2
local PROMPT_DISTANCE = 11

local Chassis = {}

local function attach(root: BasePart, part: BasePart, position: Vector3)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = root.CFrame * CFrame.new(position)
	-- Not a Weld: those belong to visible parts, which suspension presets move.
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = root.Parent
end

-- Call this while the model is still anchored.
function Chassis.build(
	model: Model,
	definition: Types.VehicleDefinition,
	handling: Types.HandlingDefinition
): Chassis
	local root = model.PrimaryPart :: BasePart
	root.CustomPhysicalProperties =
		PhysicalProperties.new(MIN_DENSITY, BODY_FRICTION, BODY_BOUNCE, 100, 1)
	DriveSurfaces.addBody(root)
	local floor = root.PivotOffset.Position.Y

	local ballast = Instance.new("Part")
	ballast.Name = "Ballast"
	-- As wide and tall as the body. In a thinner one the car has so little resistance to rolling that
	-- its springs overcorrect every frame, and it trembles from side to side while standing.
	ballast.Size = Vector3.new(root.Size.X, root.Size.Y, BALLAST_LENGTH)
	local volume = ballast.Size.X * ballast.Size.Y * ballast.Size.Z
	ballast.CustomPhysicalProperties = PhysicalProperties.new(handling.mass / volume, 0, 0)
	-- The nose points toward -Z.
	local balance = definition.dimensions.wheelbase * (0.5 - handling.frontWeight)
	attach(root, ballast, Vector3.new(0, floor + handling.centerOfMassHeight, balance))

	local seat = Instance.new("Seat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.Massless = true
	attach(root, seat, Vector3.new(0, floor + SEAT_HEIGHT, 0.6))

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DrivePrompt"
	prompt.ActionText = "Drive"
	prompt.ObjectText = definition.displayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	-- One light for both lamps, at the nose. It is off until someone drives.
	local lamp = Instance.new("Attachment")
	lamp.Name = "Headlight"
	lamp.Position = Vector3.new(0, floor + HEADLIGHT_HEIGHT, -root.Size.Z / 2)
	lamp.Parent = root
	local headlight = Instance.new("SpotLight")
	headlight.Angle = 75
	headlight.Brightness = 4
	headlight.Color = Color3.fromRGB(235, 242, 255)
	headlight.Enabled = false
	headlight.Face = Enum.NormalId.Front
	headlight.Range = 60
	headlight.Shadows = false
	headlight.Parent = lamp

	return { root = root, seat = seat, prompt = prompt, headlight = headlight }
end

return Chassis
