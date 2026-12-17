--[[
	Drives one car. Each step casts a ray down from every wheel, works out the spring and tire
	forces there, and pushes the car's single rigid body.

	Whoever owns the car's physics must run this: the driver's client while driving, and the server
	while an empty car rolls to a stop. Both run the same code with the same configuration.

	Wheels are only drawn. They are not physics parts, so they cannot catch, jam or fly off.
]]

local Workspace = game:GetService("Workspace")

local DrivingConfig = require("../Config/DrivingConfig")
local ModelContract = require("../Vehicles/ModelContract")
local Powertrain = require("./Powertrain")
local SteeringModel = require("./SteeringModel")
local SuspensionModel = require("./SuspensionModel")
local TireModel = require("./TireModel")
local Types = require("../Types")

-- Steer is positive to the left. The rest go from 0 to 1.
export type Input = { throttle: number, brake: number, steer: number, handbrake: boolean }

export type Wheel = {
	name: string,
	center: Vector3, -- at rest, from Root
	isFront: boolean,
	opposite: number, -- index of the wheel on the same axle
	compression: number,
	contact: RaycastResult?, -- what the wheel stands on
	isGrounded: boolean,
	isSliding: boolean,
	steer: number, -- radians
	spin: number, -- radians turned so far
}

export type Simulator = {
	wheels: { Wheel },
	speed: number, -- along the nose, in studs per second
	rpm: number,
	gear: number,
	label: string, -- P, R, N or D
	groundedWheels: number,
	step: (input: Input, deltaTime: number) -> (),
	-- Replaces how the car drives, without stopping it. Only the developer tools do this.
	retune: (handling: Types.HandlingDefinition, climbAssistScale: number) -> (),
}

-- Where the ray starts, above the wheel's center. High enough to start above a steep bump.
local RAY_LIFT = 1.2
-- Surfaces steeper than this are walls, not road.
local MIN_GROUND_SLOPE = 0.5
-- Long frames are simulated as if they were this long, so a stutter cannot launch the car.
local MAX_STEP = 1 / 20
local IDLE_SPIN_SMOOTHING = 8
local WHEELSPIN = 1.6
local LEVELLING_DAMPING = 2.5

local VehicleSimulator = {}

function VehicleSimulator.new(
	model: Model,
	definition: Types.VehicleDefinition,
	handling: Types.HandlingDefinition,
	ignored: { Instance }
): Simulator
	local root = model.PrimaryPart :: BasePart
	local radius = definition.dimensions.wheelDiameter / 2
	local wheelbase = definition.dimensions.wheelbase
	local engine, brakes, tires = handling.engine, handling.brakes, handling.tires
	local peakSlip = math.rad(tires.peakSlip)
	local climbAssist = DrivingConfig.climbAssist

	local rayParameters = RaycastParams.new()
	rayParameters.FilterType = Enum.RaycastFilterType.Exclude
	rayParameters.FilterDescendantsInstances = { model, table.unpack(ignored) }
	rayParameters.RespectCanCollide = true

	local wheels: { Wheel } = {}
	for _, name in ModelContract.attachmentsFor("Wheels") do
		table.insert(wheels, {
			name = name,
			center = (root:FindFirstChild(name) :: Attachment).Position,
			isFront = string.match(name, "^Front") ~= nil,
			opposite = 0,
			compression = 0,
			contact = nil,
			isGrounded = false,
			isSliding = false,
			steer = 0,
			spin = 0,
		})
	end
	for index, wheel in wheels do
		for other, candidate in wheels do
			if other ~= index and candidate.isFront == wheel.isFront then
				wheel.opposite = other
			end
		end
	end

	local powertrain = Powertrain.new(engine)
	local direction, throttle, brake, steer = 1, 0, 0, 0
	local hits: { [number]: RaycastResult } = {}
	local simulator: Simulator

	local function findGround(droop: number)
		local frame = root.CFrame
		local down = -frame.UpVector
		local reach = RAY_LIFT + radius + droop
		table.clear(hits)
		for index, wheel in wheels do
			local origin = frame * wheel.center - down * RAY_LIFT
			local hit = Workspace:Raycast(origin, down * reach, rayParameters)
			if hit and hit.Normal.Y > MIN_GROUND_SLOPE then
				hits[index] = hit
				wheel.compression = reach - droop - hit.Distance
			else
				wheel.compression = -droop
			end
			wheel.contact = hits[index]
			wheel.isGrounded = hits[index] ~= nil
			wheel.isSliding = false
		end
	end

	local function turnWheel(wheel: Wheel, speed: number, isLocked: boolean, deltaTime: number)
		if not isLocked then
			wheel.spin = (wheel.spin + speed / radius * deltaTime) % (2 * math.pi)
		end
	end

	-- Applies one wheel's spring and tire forces where it touches the ground.
	local function pushWheel(
		wheel: Wheel,
		hit: RaycastResult,
		share: number,
		frame: {
			mass: number,
			gravity: number,
			drive: number,
			handbrake: boolean,
			dt: number,
		}
	)
		local up = root.CFrame.UpVector
		-- Gravity acts all through a frame but these pushes land at its start, so a car at rest reads
		-- as falling by half a frame of gravity. Without this, the dampers would hold it too high.
		local velocity = root:GetVelocityAtPosition(hit.Position)
			+ Vector3.yAxis * (frame.gravity * frame.dt / 2)
		local load = SuspensionModel.force(
			handling.suspension,
			share,
			frame.gravity,
			wheel.compression,
			-velocity:Dot(hit.Normal),
			wheel.compression - wheels[wheel.opposite].compression
		)

		-- The wheel's directions, laid flat on the road.
		local heading = CFrame.fromAxisAngle(up, wheel.steer) * root.CFrame.LookVector
		local side = heading:Cross(hit.Normal).Unit
		local forward = hit.Normal:Cross(side)
		local forwardSpeed = velocity:Dot(forward)

		local driveShare = if wheel.isFront then engine.frontDrive else 1 - engine.frontDrive
		local brakeShare = if wheel.isFront then brakes.frontBias else 1 - brakes.frontBias
		local brakeForce = brake * brakes.force * brakeShare
		local isLocked = frame.handbrake and not wheel.isFront
		if isLocked then
			brakeForce += brakes.handbrakeForce
		end

		local along, across, isSliding = TireModel.solve({
			load = load,
			mass = share,
			forwardSpeed = forwardSpeed,
			sideSpeed = velocity:Dot(side),
			forwardPull = -frame.gravity * forward.Y,
			sidePull = -frame.gravity * side.Y,
			drive = if isLocked then 0 else frame.drive * driveShare * frame.mass / 2,
			brake = brakeForce * frame.mass / 2,
			grip = if wheel.isFront then tires.frontGrip else tires.rearGrip,
			sideGrip = if isLocked then tires.handbrakeGrip else 1,
			peakSlip = peakSlip,
			slidingGrip = tires.slidingGrip,
			deltaTime = frame.dt,
		})
		wheel.isSliding = isSliding

		local isSpinning = isSliding and throttle > 0 and driveShare > 0 and brake == 0
		turnWheel(wheel, forwardSpeed * (if isSpinning then WHEELSPIN else 1), isLocked, frame.dt)

		local assist = Powertrain.climbAssist(
			{ direction = direction, throttle = throttle, brake = brake },
			-frame.gravity * forward.Y,
			forwardSpeed,
			climbAssist,
			DrivingConfig.climbAssistSpeed
		)
		along += assist * share

		local force = hit.Normal * load + forward * along + side * across
		root:ApplyImpulseAtPosition(force * frame.dt, hit.Position)
	end

	-- Calms a slide, and keeps the car level in the air.
	local function steady(mass: number, isHandbraking: boolean, grounded: number, dt: number)
		local frame = root.CFrame
		local spin = root.AssemblyAngularVelocity
		local size = definition.dimensions
		-- Close enough to the car's real resistance to turning for an assist.
		local inertia = mass * (size.length ^ 2 + size.width ^ 2) / 12 * 0.6

		if grounded == 0 then
			local tilt = frame.UpVector:Cross(Vector3.yAxis)
			local turning = spin - frame.UpVector * spin:Dot(frame.UpVector)
			local push = tilt * handling.stability.airLevelling - turning * LEVELLING_DAMPING
			root:ApplyAngularImpulse(push * inertia * dt)
			return
		end
		if isHandbraking then
			return
		end
		local yaw = spin:Dot(frame.UpVector)
		local wanted = simulator.speed * math.tan(wheels[1].steer) / wheelbase
		-- Only ever slows a spin, so it never steers for the player.
		if yaw * wanted < 0 or math.abs(yaw) > math.abs(wanted) then
			local excess = if yaw * wanted < 0 then yaw else yaw - wanted
			local strength = handling.stability.yawDamping * grounded / #wheels
			root:ApplyAngularImpulse(frame.UpVector * (-excess * strength * inertia * dt))
		end
	end

	local function step(input: Input, deltaTime: number)
		local dt = math.clamp(deltaTime, 1 / 240, MAX_STEP)
		local gravity = Workspace.Gravity
		local mass = root.AssemblyMass
		local velocity = root.AssemblyLinearVelocity
		local speed = velocity:Dot(root.CFrame.LookVector)

		local pedals = Powertrain.readPedals(direction, input.throttle, input.brake, speed)
		direction = pedals.direction
		throttle = SteeringModel.approach(throttle, pedals.throttle, engine.throttleResponse * dt)
		if pedals.throttle == 0 then
			throttle = 0
		end
		brake = SteeringModel.approach(brake, pedals.brake, brakes.response * dt)
		if pedals.brake == 0 then
			brake = 0
		end
		steer = SteeringModel.step(handling.steering, steer, input.steer, dt)
		local angle = steer * SteeringModel.lockAngle(handling, speed, wheelbase, gravity)

		local eased = { direction = direction, throttle = throttle, brake = brake }
		local drive = Powertrain.step(engine, powertrain, eased, speed, dt)

		findGround(SuspensionModel.droop(handling.suspension, gravity))
		local grounded = 0
		for index, wheel in wheels do
			wheel.steer = if wheel.isFront then angle else 0
			local hit = hits[index]
			if hit then
				grounded += 1
				local axle = if wheel.isFront
					then handling.frontWeight
					else 1 - handling.frontWeight
				pushWheel(wheel, hit, mass * axle / 2, {
					mass = mass,
					gravity = gravity,
					drive = drive,
					handbrake = input.handbrake,
					dt = dt,
				})
			else
				-- In the air, a driven wheel follows the engine and the others keep turning.
				local blend = math.min(IDLE_SPIN_SMOOTHING * dt, 1)
				turnWheel(wheel, speed * (1 + throttle * blend), input.handbrake, dt)
			end
		end

		if speed ~= 0 or velocity.Magnitude > 0.1 then
			local resistance = Powertrain.resistance(engine, velocity.Magnitude)
			root:ApplyImpulse(-velocity.Unit * resistance * mass * dt)
		end
		simulator.speed = speed
		steady(mass, input.handbrake, grounded, dt)

		simulator.rpm = powertrain.rpm
		simulator.gear = powertrain.gear
		simulator.label = Powertrain.label(pedals, speed, input.handbrake)
		simulator.groundedWheels = grounded
	end

	local function retune(tuned: Types.HandlingDefinition, climbAssistScale: number)
		handling = tuned
		engine, brakes, tires = tuned.engine, tuned.brakes, tuned.tires
		peakSlip = math.rad(tires.peakSlip)
		climbAssist = DrivingConfig.climbAssist * climbAssistScale
	end

	simulator = {
		wheels = wheels,
		speed = 0,
		rpm = engine.idleRpm,
		gear = 1,
		label = "P",
		groundedWheels = 0,
		step = step,
		retune = retune,
	}
	return simulator
end

return VehicleSimulator
