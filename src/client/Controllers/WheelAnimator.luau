--[[
	Shows the wheels of every driven car turning, steering and following the road.

	The player's own car uses its simulator's exact values. For other players' cars only the body's
	movement arrives over the network, so their wheels are worked out from that.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local VehicleAppearance = require(ReplicatedStorage.Shared.Vehicles.VehicleAppearance)
local VehicleSimulator = require(ReplicatedStorage.Shared.Driving.VehicleSimulator)

-- Wheels further than this from the camera are too small to see turning.
local MAX_VIEW_DISTANCE = 250
local MIN_TURNING_SPEED = 6
local MAX_STEER = math.rad(35)
local RAY_LIFT = 1.2
local MAX_TRAVEL = 0.45
local SMOOTHING = 14

type Pose = { travel: number, steer: number, spin: number }
type Car = {
	root: BasePart,
	radius: number,
	wheelbase: number,
	welds: { VehicleAppearance.WheelWeld },
	poses: { [string]: Pose },
	simulator: VehicleSimulator.Simulator?,
	rayParameters: RaycastParams,
}

local vehiclesFolder = Workspace:WaitForChild(Constants.VEHICLES_FOLDER_NAME)
local cars: { [Model]: Car } = {}
local connection: RBXScriptConnection? = nil
local ownModel: Model? = nil
local ownSimulator: VehicleSimulator.Simulator? = nil

local WheelAnimator = {}

-- Works out the pose of someone else's wheel from how the body moves.
local function estimate(car: Car, item: VehicleAppearance.WheelWeld, pose: Pose, deltaTime: number)
	local frame = car.root.CFrame
	local speed = car.root.AssemblyLinearVelocity:Dot(frame.LookVector)
	pose.spin = (pose.spin + speed / car.radius * deltaTime) % (2 * math.pi)

	local steer = 0
	if string.match(item.wheel, "^Front") and math.abs(speed) > MIN_TURNING_SPEED then
		local yaw = car.root.AssemblyAngularVelocity:Dot(frame.UpVector)
		steer = math.clamp(math.atan(car.wheelbase * yaw / speed), -MAX_STEER, MAX_STEER)
	end

	local reach = RAY_LIFT + car.radius + MAX_TRAVEL
	local origin = frame * (item.center.Position + Vector3.yAxis * RAY_LIFT)
	local hit = Workspace:Raycast(origin, -frame.UpVector * reach, car.rayParameters)
	local travel = if hit then reach - MAX_TRAVEL - hit.Distance else -MAX_TRAVEL

	local blend = 1 - math.exp(-SMOOTHING * deltaTime)
	pose.steer += (steer - pose.steer) * blend
	pose.travel += (travel - pose.travel) * blend
end

local function animate(car: Car, deltaTime: number)
	local simulator = car.simulator
	if simulator then
		local blend = 1 - math.exp(-SMOOTHING * 3 * deltaTime)
		for _, wheel in simulator.wheels do
			local pose = car.poses[wheel.name]
			pose.travel += (wheel.compression - pose.travel) * blend
			pose.steer, pose.spin = wheel.steer, wheel.spin
		end
	end

	local estimated: { [string]: boolean } = {}
	for _, item in car.welds do
		local pose = car.poses[item.wheel]
		if not simulator and not estimated[item.wheel] then
			estimated[item.wheel] = true
			estimate(car, item, pose, deltaTime)
		end
		VehicleAppearance.poseWheel(item, pose.travel, pose.steer, pose.spin)
	end
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	for _, car in cars do
		local isNear = camera
			and (camera.CFrame.Position - car.root.Position).Magnitude < MAX_VIEW_DISTANCE
		if isNear then
			animate(car, deltaTime)
		end
	end
end

local function remove(model: Model)
	cars[model] = nil
	if next(cars) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function add(model: Model)
	local definition = VehicleAppearance.getDefinition(model)
	local root = model.PrimaryPart
	-- Someone else's car may not have streamed in yet.
	if not definition or not root then
		return
	end
	local rayParameters = RaycastParams.new()
	rayParameters.FilterType = Enum.RaycastFilterType.Exclude
	rayParameters.FilterDescendantsInstances = { vehiclesFolder }
	rayParameters.RespectCanCollide = true

	local welds = VehicleAppearance.getWheelWelds(model)
	local poses: { [string]: Pose } = {}
	for _, item in welds do
		poses[item.wheel] = { travel = 0, steer = 0, spin = 0 }
	end
	cars[model] = {
		root = root,
		radius = definition.dimensions.wheelDiameter / 2,
		wheelbase = definition.dimensions.wheelbase,
		welds = welds,
		poses = poses,
		simulator = if model == ownModel then ownSimulator else nil,
		rayParameters = rayParameters,
	}
	connection = connection or RunService.PreRender:Connect(update)
end

local function refresh(model: Model)
	remove(model)
	if model:GetAttribute(Constants.DRIVER_ATTRIBUTE) ~= nil then
		add(model)
	end
end

-- Uses `simulator` for the player's own car, or stops doing so when it is nil.
function WheelAnimator.setOwn(model: Model, simulator: VehicleSimulator.Simulator?)
	ownModel, ownSimulator = model, simulator
	refresh(model)
end

function WheelAnimator.start()
	local function watch(child: Instance)
		if child:IsA("Model") then
			child:GetAttributeChangedSignal(Constants.DRIVER_ATTRIBUTE):Connect(function()
				refresh(child)
			end)
			child:GetPropertyChangedSignal("PrimaryPart"):Connect(function()
				refresh(child)
			end)
			refresh(child)
		end
	end
	vehiclesFolder.ChildAdded:Connect(watch)
	vehiclesFolder.ChildRemoved:Connect(function(child)
		if child:IsA("Model") then
			remove(child)
		end
	end)
	for _, child in vehiclesFolder:GetChildren() do
		watch(child)
	end
end

return WheelAnimator
