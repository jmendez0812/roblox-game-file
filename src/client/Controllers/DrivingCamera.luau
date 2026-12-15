--[[
	Third-person camera for driving. It follows behind and above the car, eases into turns, backs
	off with speed, and stays out of walls. The player can look around with the right mouse button,
	the right stick or a finger, and it swings back behind the car once they stop.

	`start` takes over the camera and `stop` hands it back. Both are safe to call at any time.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RENDER_STEP_NAME = "DrivingCamera"
-- V steps through these. The mouse wheel goes anywhere between the limits.
local DISTANCES = { 17, 23, 31 }
local MIN_DISTANCE = 12
local MAX_DISTANCE = 42
local SPEED_DISTANCE = 4
local FOCUS_HEIGHT = 2.6
local PITCH = math.rad(13)
local MIN_PITCH = math.rad(-6)
local MAX_PITCH = math.rad(70)

local FIELD_OF_VIEW = 68
local SPEED_FIELD_OF_VIEW = 14
-- The speed, in studs per second, at which the view is widest.
local FULL_SPEED = 200

-- Larger follows more tightly.
local YAW_FOLLOW = 5.5
local HEIGHT_FOLLOW = 9
local SLOPE_FOLLOW = 3
local DISTANCE_FOLLOW = 5
local LOOK_FOLLOW = 16
-- How much the view turns toward where the car is going instead of where it points, in a slide.
local DRIFT_SHARE = 0.35
local DRIFT_SPEED = 25
local SLOPE_SHARE = 0.6
-- The car surges ahead a little when it accelerates and comes closer when it brakes.
local SURGE = 0.035
local MAX_SURGE = 1.8

local RETURN_DELAY = 1.6
local RETURN_SPEED = 8
local RETURN_FOLLOW = 2.5

local WALL_RADIUS = 0.7
local LOOK_RADIANS_PER_PIXEL = 0.006
local WHEEL_STUDS = 2.5
local STICK_RADIANS_PER_SECOND = 2.8
local STICK_DEADZONE = 0.15

type Follow = {
	root: BasePart,
	yaw: number,
	height: number,
	slope: number,
	distance: number,
	surge: number,
	lastSpeed: number,
}

local follow: Follow? = nil
local connections: { RBXScriptConnection } = {}
local wantedDistance = DISTANCES[1]
local preset = 1
local look = Vector2.zero -- wanted yaw and pitch away from straight behind
local shownLook = Vector2.zero
local idleTime = 0
local stick = Vector2.zero
local touches: { [InputObject]: Vector3 } = {}
local previousFieldOfView = 70
local rayParameters = RaycastParams.new()

local DrivingCamera = {}

local function ease(rate: number, deltaTime: number): number
	return 1 - math.exp(-rate * deltaTime)
end

-- The shortest turn from one direction to another.
local function turnBetween(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local function lookBy(x: number, y: number)
	look = Vector2.new(look.X + x, math.clamp(look.Y + y, MIN_PITCH - PITCH, MAX_PITCH - PITCH))
	idleTime = 0
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local state = follow
	if not camera or not state or not state.root.Parent then
		return
	end
	local frame = state.root.CFrame
	local velocity = state.root.AssemblyLinearVelocity
	local ground = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = velocity:Dot(frame.LookVector)
	local pace = math.clamp(ground.Magnitude / FULL_SPEED, 0, 1)

	-- Face the way the car points, and partly the way it is sliding. A car on its nose has no yaw.
	local forward = frame.LookVector
	if Vector3.new(forward.X, 0, forward.Z).Magnitude > 0.2 then
		local target = yawOf(forward)
		if speed > DRIFT_SPEED then
			target += turnBetween(target, yawOf(ground)) * DRIFT_SHARE
		end
		state.yaw += turnBetween(state.yaw, target) * ease(YAW_FOLLOW, deltaTime)
	end
	local slope = math.asin(math.clamp(forward.Y, -1, 1)) * SLOPE_SHARE
	state.slope += (slope - state.slope) * ease(SLOPE_FOLLOW, deltaTime)
	state.height += (frame.Position.Y - state.height) * ease(HEIGHT_FOLLOW, deltaTime)

	local acceleration = (speed - state.lastSpeed) / math.max(deltaTime, 1 / 240)
	state.lastSpeed = speed
	local surge = math.clamp(acceleration * SURGE, -MAX_SURGE, MAX_SURGE)
	state.surge += (surge - state.surge) * ease(SLOPE_FOLLOW, deltaTime)

	if stick.Magnitude > STICK_DEADZONE then
		local step = STICK_RADIANS_PER_SECOND * deltaTime
		lookBy(-stick.X * step, -stick.Y * step)
	end
	local isLooking = next(touches) ~= nil
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	idleTime = if isLooking then 0 else idleTime + deltaTime
	if idleTime > RETURN_DELAY and ground.Magnitude > RETURN_SPEED then
		look = look:Lerp(Vector2.zero, ease(RETURN_FOLLOW, deltaTime))
	end
	shownLook = shownLook:Lerp(look, ease(LOOK_FOLLOW, deltaTime))

	local focus = Vector3.new(frame.Position.X, state.height + FOCUS_HEIGHT, frame.Position.Z)
	local facing = CFrame.Angles(0, state.yaw + shownLook.X, 0)
		* CFrame.Angles(state.slope - PITCH - shownLook.Y, 0, 0)
	local distance = wantedDistance + SPEED_DISTANCE * pace + state.surge

	-- Come closer at once when something is in the way, and back off again smoothly.
	local hit =
		Workspace:Spherecast(focus, WALL_RADIUS, -facing.LookVector * distance, rayParameters)
	local free = if hit then math.max(hit.Distance, 2) else distance
	state.distance = if free < state.distance
		then free
		else state.distance + (free - state.distance) * ease(DISTANCE_FOLLOW, deltaTime)

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FIELD_OF_VIEW + SPEED_FIELD_OF_VIEW * pace * pace
	camera.CFrame = facing + focus - facing.LookVector * state.distance
	camera.Focus = CFrame.new(focus)
end

local function onInputBegan(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	elseif input.UserInputType == Enum.UserInputType.Touch and not processed then
		touches[input] = input.Position
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseMovement then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			lookBy(-input.Delta.X * LOOK_RADIANS_PER_PIXEL, input.Delta.Y * LOOK_RADIANS_PER_PIXEL)
		end
	elseif kind == Enum.UserInputType.MouseWheel and not processed then
		wantedDistance =
			math.clamp(wantedDistance - input.Position.Z * WHEEL_STUDS, MIN_DISTANCE, MAX_DISTANCE)
	elseif kind == Enum.UserInputType.Touch then
		local last = touches[input]
		if last then
			local delta = input.Position - last
			lookBy(-delta.X * LOOK_RADIANS_PER_PIXEL, delta.Y * LOOK_RADIANS_PER_PIXEL)
			touches[input] = input.Position
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.new(input.Position.X, input.Position.Y)
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	elseif input.UserInputType == Enum.UserInputType.Touch then
		touches[input] = nil
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.zero
	end
end

-- Steps to the next distance.
function DrivingCamera.nextDistance()
	preset = preset % #DISTANCES + 1
	wantedDistance = DISTANCES[preset]
end

-- Swings back behind the car at the normal distance.
function DrivingCamera.center()
	look = Vector2.zero
	wantedDistance = DISTANCES[preset]
end

function DrivingCamera.start(root: BasePart)
	DrivingCamera.stop()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	previousFieldOfView = camera.FieldOfView
	look, shownLook = Vector2.zero, Vector2.zero
	follow = {
		root = root,
		yaw = yawOf(root.CFrame.LookVector),
		height = root.Position.Y,
		slope = 0,
		distance = math.clamp((camera.CFrame.Position - root.Position).Magnitude, 4, MAX_DISTANCE),
		surge = 0,
		lastSpeed = 0,
	}
	-- Only the world blocks the view. Cars and players passing behind must not make it jump.
	rayParameters.FilterType = Enum.RaycastFilterType.Include
	rayParameters.FilterDescendantsInstances = {
		Workspace:FindFirstChild("Garage") :: Instance,
		Workspace:FindFirstChild("TestTrack") :: Instance,
	}
	connections = {
		UserInputService.InputBegan:Connect(onInputBegan),
		UserInputService.InputChanged:Connect(onInputChanged),
		UserInputService.InputEnded:Connect(onInputEnded),
	}
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, update)
end

function DrivingCamera.stop()
	if not follow then
		return
	end
	follow = nil
	RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(touches)
	stick = Vector2.zero
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default

	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = previousFieldOfView
		camera.CameraType = Enum.CameraType.Custom
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

return DrivingCamera
