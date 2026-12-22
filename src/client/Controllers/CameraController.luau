--[[
	Orbit camera for inspecting a vehicle with mouse, touch or gamepad.

	`focus` takes over the camera and `release` always hands it back. Both are safe to
	call at any time, including twice in a row.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraObstacles = require("./CameraObstacles")

local RENDER_STEP_NAME = "VehicleOrbitCamera"
local FIELD_OF_VIEW = 50
-- Tall screens widen the view until it covers at least this angle from side to side.
local MIN_HORIZONTAL_VIEW = math.rad(45)
local START_YAW = math.rad(-35)
local START_PITCH = math.rad(14)
local MIN_PITCH = math.rad(3)
local MAX_PITCH = math.rad(65)
local MIN_DISTANCE = 11
local MAX_DISTANCE = 36
-- Larger values leave more empty space around the vehicle.
local FRAMING = 0.8
local FOCUS_HEIGHT = 2
local MIN_CAMERA_HEIGHT = 1
local WALL_RADIUS = 0.5
local SMOOTHING = 12

local DRAG_RADIANS_PER_PIXEL = 0.008
local WHEEL_STUDS = 2.5
local STICK_RADIANS_PER_SECOND = 2.4
local STICK_DEADZONE = 0.15
local TRIGGER_STUDS_PER_SECOND = 18

type Orbit = { yaw: number, pitch: number, distance: number }

local target: Model? = nil
local goal: Orbit = { yaw = 0, pitch = 0, distance = 0 }
local current: Orbit = { yaw = 0, pitch = 0, distance = 0 }
local connections: { RBXScriptConnection } = {}
local obstacles = CameraObstacles.parameters()
local previousFieldOfView = 70
local previousView = CFrame.identity

-- Share of the screen covered by interface, so the vehicle can be centred in the rest.
local coveredRight, coveredBottom = 0, 0

local dragPositions: { [InputObject]: Vector3 } = {}
local mouseDragPosition: Vector3? = nil
local stick = Vector2.zero
local zoomOut, zoomIn = 0, 0

local CameraController = {}
local workPoint: Vector3? = nil
local workOffset = Vector3.zero

local function zoomBy(studs: number)
	goal.distance = math.clamp(goal.distance + studs, MIN_DISTANCE, MAX_DISTANCE)
end

local function orbitBy(yaw: number, pitch: number)
	goal.yaw += yaw
	goal.pitch = math.clamp(goal.pitch + pitch, MIN_PITCH, MAX_PITCH)
end

local function drag(delta: Vector3)
	orbitBy(-delta.X * DRAG_RADIANS_PER_PIXEL, delta.Y * DRAG_RADIANS_PER_PIXEL)
end

-- Half the view's height and width at a distance of one stud.
local function viewSlopes(camera: Camera): (number, number)
	local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local vertical = math.max(
		math.tan(math.rad(FIELD_OF_VIEW / 2)),
		math.tan(MIN_HORIZONTAL_VIEW / 2) / math.max(aspect, 0.1)
	)
	return vertical, vertical * aspect
end

-- How far back the camera must be for the vehicle to fit the uncovered part of the screen.
local function fittingDistance(model: Model, camera: Camera): number
	local _, horizontal = viewSlopes(camera)
	local usableWidth = horizontal * (1 - coveredRight)
	local length = model:GetExtentsSize().Magnitude
	return math.clamp(length * FRAMING / usableWidth, MIN_DISTANCE + 3, MAX_DISTANCE)
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local model = target
	if not camera or not model then
		return
	end

	if stick.Magnitude > STICK_DEADZONE then
		local step = STICK_RADIANS_PER_SECOND * deltaTime
		orbitBy(stick.X * step, -stick.Y * step)
	end
	zoomBy((zoomOut - zoomIn) * TRIGGER_STUDS_PER_SECOND * deltaTime)

	local alpha = 1 - math.exp(-SMOOTHING * deltaTime)
	current.yaw += (goal.yaw - current.yaw) * alpha
	current.pitch += (goal.pitch - current.pitch) * alpha
	current.distance += (goal.distance - current.distance) * alpha

	local pivot = model:GetPivot()
	local center = pivot.Position + Vector3.new(0, FOCUS_HEIGHT, 0)
	workOffset = workOffset:Lerp(
		if workPoint then workPoint - center else Vector3.zero,
		1 - math.exp(-6 * deltaTime)
	)
	local focus = center + workOffset
	local direction = (pivot.Rotation * CFrame.Angles(0, current.yaw, 0) * CFrame.Angles(
		current.pitch,
		0,
		0
	)).LookVector
	-- Stay inside the room.
	local position = focus + direction * current.distance
	local offset = position - focus
	local free = CameraObstacles.distance(focus, offset, WALL_RADIUS, obstacles)
	if free then
		position = focus + offset.Unit * math.max(free, 1)
	end
	position = Vector3.new(
		position.X,
		math.max(position.Y, pivot.Position.Y + MIN_CAMERA_HEIGHT),
		position.Z
	)

	-- Turn, rather than move, the camera so the vehicle sits in the uncovered part.
	local vertical, horizontal = viewSlopes(camera)
	local aim = CFrame.Angles(0, -math.atan(coveredRight * horizontal), 0)
		* CFrame.lookAt(position, focus).Rotation
		* CFrame.Angles(-math.atan(coveredBottom * vertical), 0, 0)

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = math.deg(2 * math.atan(vertical))
	camera.CFrame = aim + position
end

local function touchCount(): number
	local count = 0
	for _ in dragPositions do
		count += 1
	end
	return count
end

local function onInputBegan(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseButton2
	then
		mouseDragPosition = input.Position
	elseif input.UserInputType == Enum.UserInputType.Touch then
		dragPositions[input] = input.Position
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.MouseMovement then
		if mouseDragPosition then
			drag(input.Position - mouseDragPosition)
			mouseDragPosition = input.Position
		end
	elseif inputType == Enum.UserInputType.Touch then
		local last = dragPositions[input]
		if last then
			-- With two fingers down the gesture is a pinch, handled by TouchPinch.
			if touchCount() == 1 then
				drag(input.Position - last)
			end
			dragPositions[input] = input.Position
		end
	elseif inputType == Enum.UserInputType.MouseWheel then
		if not processed then
			zoomBy(-input.Position.Z * WHEEL_STUDS)
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
		zoomOut = input.Position.Z
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		zoomIn = input.Position.Z
	end
end

local function onInputEnded(input: InputObject)
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseButton2
	then
		mouseDragPosition = nil
	elseif input.UserInputType == Enum.UserInputType.Touch then
		dragPositions[input] = nil
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.zero
	elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
		zoomOut = 0
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		zoomIn = 0
	end
end

-- Tells the camera how much of the screen is covered, each as a fraction from 0 to 1.
function CameraController.setCoveredArea(right: number, bottom: number)
	coveredRight, coveredBottom = right, bottom
	local camera = Workspace.CurrentCamera
	if target and camera then
		goal.distance = fittingDistance(target, camera)
	end
end

-- Swings the camera round the vehicle. 0 degrees looks at the nose, 180 at the rear.
function CameraController.lookFrom(degrees: number)
	local turn = math.rad(degrees) - goal.yaw
	-- Go the short way round.
	goal.yaw += (turn + math.pi) % (2 * math.pi) - math.pi
end

-- Approach each work area using the same orbit and obstacle handling.
function CameraController.workAt(point: Vector3?, yaw: number, pitch: number)
	if not target or not workspace.CurrentCamera then
		return
	end
	workPoint = point
	CameraController.lookFrom(yaw)
	goal.pitch = math.rad(pitch)
	goal.distance = if point then 12 else fittingDistance(target, workspace.CurrentCamera)
end

function CameraController.focus(model: Model)
	CameraController.release()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	target = model
	obstacles = CameraObstacles.parameters()
	previousFieldOfView = camera.FieldOfView
	previousView = camera.CFrame
	goal = {
		yaw = START_YAW,
		pitch = START_PITCH,
		distance = fittingDistance(model, camera),
	}
	current = table.clone(goal)
	-- Begin slightly away from the goal so the view eases in.
	current.yaw -= math.rad(25)
	current.distance += 4

	local lastPinchScale = 1
	connections = {
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			goal.distance = fittingDistance(model, camera)
		end),
		UserInputService.InputBegan:Connect(onInputBegan),
		UserInputService.InputChanged:Connect(onInputChanged),
		UserInputService.InputEnded:Connect(onInputEnded),
		UserInputService.TouchPinch:Connect(function(_, scale, _, state, processed)
			if state == Enum.UserInputState.Begin then
				lastPinchScale = 1
			end
			if not processed and scale > 0 then
				zoomBy(goal.distance * (lastPinchScale / scale - 1))
			end
			lastPinchScale = math.max(scale, 0.01)
		end),
	}
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, update)
end

function CameraController.release()
	if not target then
		return
	end
	target = nil
	workPoint = nil
	workOffset = Vector3.zero
	RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(dragPositions)
	mouseDragPosition = nil
	stick = Vector2.zero
	zoomOut, zoomIn = 0, 0

	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = previousFieldOfView
		-- The normal camera continues from here, so the player faces the way they did before.
		camera.CFrame = previousView
		camera.CameraType = Enum.CameraType.Custom
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

return CameraController
