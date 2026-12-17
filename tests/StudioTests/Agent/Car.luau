--[[
	Drives the player's car with the game's own controls and measures what it does. Distances are in
	studs, speeds in studs per second. The driver's client owns the car's physics, so this can also
	put it somewhere already moving.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client") :: any
local DrivingController = (require)(client.Controllers.DrivingController) :: any
local DrivingInput = (require)(client.Controllers.DrivingInput) :: any
local RemoteClient = (require)(client.Network.RemoteClient) :: any
local VehicleController = (require)(client.Controllers.VehicleController) :: any

-- A car that moves less than this for a while, with its pedal down, is stuck.
local STUCK_SPEED = 0.6
local STUCK_SECONDS = 2.5

export type Point = { at: Vector3, speed: number }

local Car = {
	model = nil :: any,
	root = nil :: any,
}

Car.leave = DrivingController.leave
Car.invoke = RemoteClient.invoke

function Car.format(value: number): string
	return string.format("%.2f", value)
end

function Car.waitUntil(seconds: number, check: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if check() then
			return true
		end
		task.wait()
	end
	-- It may have become true during the last wait. Callers that act in step with the server would
	-- otherwise miss it every time.
	return check()
end

function Car.waitFor(vehicleId: string): boolean
	local isHere = Car.waitUntil(8, function()
		local model = VehicleController.getOwn()
		return model ~= nil
			and model:GetAttribute("VehicleId") == vehicleId
			and model.PrimaryPart ~= nil
			and model.PrimaryPart:FindFirstChild("DrivePrompt") ~= nil
	end)
	Car.model = VehicleController.getOwn()
	Car.root = Car.model and Car.model.PrimaryPart
	return isHere
end

local ENTER_TRIES = 4
local CAREFUL_SPEED = 12
local held: { [string]: number } = {}

local function hold()
	for _, name in { "Throttle", "Brake", "Left", "Right", "Handbrake" } do
		DrivingInput.set(name, "Test", held[name] or 0)
	end
end

-- Holds these controls until the next call. The game lets go of every key when its window loses
-- focus, which happens all the time with several test windows, so they are pressed again each step.
function Car.press(controls: { [string]: number })
	held = controls
	hold()
end
RunService.PreSimulation:Connect(hold)

function Car.speed(): number
	return Car.root.AssemblyLinearVelocity:Dot(Car.root.CFrame.LookVector)
end

function Car.tilt(): number
	return math.deg(math.acos(math.clamp(Car.root.CFrame.UpVector.Y, -1, 1)))
end

-- Degrees between where the car points and where it goes.
function Car.slip(): number
	local velocity = Car.root.AssemblyLinearVelocity
	local side = velocity:Dot(Car.root.CFrame.RightVector)
	return if velocity.Magnitude < 8
		then 0
		else math.deg(math.atan2(math.abs(side), math.abs(Car.speed())))
end

-- Puts the car on the ground, already moving.
function Car.place(x: number, z: number, heading: Vector3, startSpeed: number)
	Car.press({})
	Car.model:PivotTo(CFrame.lookAlong(Vector3.new(x, 0, z), heading))
	Car.root.AssemblyAngularVelocity = Vector3.zero
	Car.root.AssemblyLinearVelocity = heading * startSpeed
	RunService.PostSimulation:Wait()
end

-- Watches the car until `seconds` pass or `isDone` says so. Returns the extremes it saw.
function Car.watch(seconds: number, isDone: (() -> boolean)?)
	local seen = { time = 0, tilt = 0, height = 0, slip = 0, slipAt = "", spin = 0, speed = 0 }
	while seen.time < seconds do
		seen.time += RunService.PostSimulation:Wait()
		seen.tilt = math.max(seen.tilt, Car.tilt())
		seen.height = math.max(seen.height, Car.model:GetPivot().Position.Y)
		if Car.slip() > seen.slip then
			seen.slip = Car.slip()
			seen.slipAt = `{Car.format(Car.speed())} studs/s at x {Car.format(Car.root.Position.X)}`
		end
		seen.spin = math.max(seen.spin, Car.root.AssemblyAngularVelocity.Magnitude)
		seen.speed = math.max(seen.speed, math.abs(Car.speed()))
		if isDone and isDone() then
			break
		end
	end
	return seen
end

-- The middle of the heights over `seconds`. One long frame makes a standing car dip for a moment, so
-- a single reading can be wrong.
function Car.restingHeight(seconds: number): number
	local heights: { number } = {}
	local time = 0
	while time < seconds do
		time += RunService.PostSimulation:Wait()
		table.insert(heights, Car.model:GetPivot().Position.Y)
	end
	table.sort(heights)
	return heights[math.ceil(#heights / 2)]
end

function Car.stop()
	-- With the pedal against the car's motion, as a person would. The handbrake alone slides.
	Car.press(if Car.speed() < 0 then { Throttle = 1 } else { Brake = 1 })
	Car.watch(4, function()
		return math.abs(Car.speed()) < 2
	end)
	Car.press({ Handbrake = 1 })
	Car.watch(1, function()
		return math.abs(Car.speed()) < 0.5
	end)
	Car.press({})
end

-- Puts the car upside down, or on its side with `roll` of a half turn, still facing `heading`.
function Car.flip(x: number, z: number, heading: Vector3, roll: number?)
	Car.press({})
	Car.model:PivotTo(
		CFrame.lookAlong(Vector3.new(x, 4, z), heading) * CFrame.Angles(0, 0, math.pi * (roll or 1))
	)
	Car.root.AssemblyLinearVelocity = Vector3.zero
	Car.root.AssemblyAngularVelocity = Vector3.zero
end

local function isObstacle(part: BasePart): boolean
	local isOwn = part:IsDescendantOf(Car.model) or part:IsDescendantOf(player.Character)
	-- Car bodies pass through the ramps: see DriveSurfaces.
	return part.CanCollide
		and not isOwn
		and part.Name ~= "Ground"
		and part.CollisionGroup ~= "DriveSurface"
end

-- "PRP_Lobby_TwoPostLift_01/COL_4": many parts share the last name.
local function nameOf(part: BasePart): string
	local parent = part.Parent
	local owner = parent and parent.Parent
	return if owner
			and owner:IsA("Model")
			and owner ~= Workspace
		then `{owner.Name}/{(parent :: Instance).Name}/{part.Name}`
		else `{if parent then parent.Name else "?"}/{part.Name}`
end

-- Solid things the car's body is inside or against, apart from the ground.
function Car.touching(): { string }
	local names = {}
	local size = Car.root.Size + Vector3.one * 0.4
	for _, part in Workspace:GetPartBoundsInBox(Car.root.CFrame, size) do
		if isObstacle(part) then
			table.insert(names, nameOf(part))
		end
	end
	return names
end

function Car.isDriving(): boolean
	return Car.model ~= nil and Car.model:GetAttribute("DriverUserId") == player.UserId
end

-- Walks up to the driver's door and uses the prompt, as a player would.
function Car.enter(): boolean
	local character = player.Character :: any
	character:PivotTo(Car.model:GetPivot() * CFrame.new(-5.5, 3, 0))
	task.wait(0.5)
	local prompt = Car.root:WaitForChild("DrivePrompt", 5)
	local isIn = false
	-- The prompt only answers once it shows, which takes a while in a window behind another one:
	-- Windows slows those to a few frames a second.
	for _ = 1, ENTER_TRIES do
		prompt:InputHoldBegin()
		task.wait(0.1)
		prompt:InputHoldEnd()
		isIn = Car.waitUntil(1.5, Car.isDriving)
		if isIn then
			break
		end
	end
	local isFree = isIn and Car.waitUntil(2, function()
		return not Car.root.Anchored
	end)
	if not isFree then
		local away = (character:GetPivot().Position - Car.root.Position).Magnitude
		print(
			`[StudioTest] could not enter: driving {isIn}, parked {Car.root.Anchored}, prompt on `
				.. `{prompt.Enabled}, {away} studs away, frame {RunService.PreRender:Wait()} s`
		)
	end
	return isFree
end

-- Resets the car and waits until the driver has it back.
function Car.reset(): any
	local result = RemoteClient.invoke("ResetVehicle")
	task.wait(0.1)
	Car.waitUntil(2, function()
		return not Car.root.Anchored
	end)
	return result
end

-- Steers along `path`, points a few studs apart with the speed wanted at each, and keeps count of
-- everything solid the body hits. Ends at the last point, after `seconds`, or when stuck.
function Car.follow(path: { Point }, seconds: number, isReverse: boolean?)
	local root = Car.root
	local way = if isReverse then -1 else 1
	local seen = {
		time = 0,
		worst = 0,
		-- Sideways only, where `worst` also counts the gap between two points.
		aside = 0,
		tilt = 0,
		hits = {} :: { string },
		drops = 0,
		finished = false,
		stuckAt = nil :: string?,
	}
	local touch = root.Touched:Connect(function(part)
		if isObstacle(part) then
			local at = root.Position
			table.insert(seen.hits, `{nameOf(part)} at {Car.format(at.X)}, {Car.format(at.Z)}`)
		end
	end)
	local index, lastSpeed, still = 1, Car.speed() * way, 0
	local pedal = 0
	-- Backwards, a car is led by its rear wheels. Steering by its middle makes it swing about.
	local lead = if isReverse then Vector3.new(0, 0, root.Size.Z * 0.35) else Vector3.zero
	local gain = if isReverse then 1.4 else 2.5
	while seen.time < seconds do
		local deltaTime = RunService.PostSimulation:Wait()
		seen.time += deltaTime
		seen.tilt = math.max(seen.tilt, Car.tilt())
		local position = root.Position * Vector3.new(1, 0, 1)
		local nearest = math.huge
		for look = index, math.min(index + 40, #path) do
			local distance = (path[look].at * Vector3.new(1, 0, 1) - position).Magnitude
			if distance < nearest then
				nearest, index = distance, look
			end
		end
		seen.worst = math.max(seen.worst, nearest)
		if #path > 1 then
			local a, b = path[math.max(index - 1, 1)].at, path[math.min(index + 1, #path)].at
			local along = ((b - a) * Vector3.new(1, 0, 1)).Unit
			local aside = (position - path[index].at * Vector3.new(1, 0, 1)):Cross(along).Magnitude
			seen.aside = math.max(seen.aside, aside)
		end
		if index >= #path then
			seen.finished = true
			break
		end
		local now = Car.speed() * way
		if now < lastSpeed - 6 then
			seen.drops += 1
		end
		lastSpeed = now
		still = if math.abs(now) < STUCK_SPEED then still + deltaTime else 0
		if still > STUCK_SECONDS then
			seen.stuckAt =
				`{Car.format(position.X)}, {Car.format(root.Position.Y)}, {Car.format(position.Z)}`
			break
		end

		local ahead = 6 + math.abs(now) * 0.3 + lead.Z
		-- Near the end, aim along the last stretch and past it. Aiming at the end itself would turn the
		-- wheel hard as the car reaches it.
		local target = path[#path].at * Vector3.new(1, 0, 1)
		if #path > 1 then
			local last = target - path[#path - 1].at * Vector3.new(1, 0, 1)
			if last.Magnitude < 0.01 and #path > 2 then
				last = target - path[#path - 2].at * Vector3.new(1, 0, 1)
			end
			if last.Magnitude > 0.01 then
				target += last.Unit * ahead
			end
		end
		for look = index, #path do
			local at = path[look].at * Vector3.new(1, 0, 1)
			if (at - position).Magnitude > ahead then
				target = at
				break
			end
		end
		local toward = root.CFrame:PointToObjectSpace(target + Vector3.yAxis * root.Position.Y)
			- lead
		local steer = math.clamp(math.atan2(-toward.X, -toward.Z * way) * gain, -1, 1)
		local wanted = path[index].speed
		local go = if now < wanted - 2 then 1 elseif now < wanted + 4 then 0.25 else 0
		if wanted <= CAREFUL_SPEED then
			-- Just enough pedal to get up a ramp: full throttle would jump over the top of it.
			pedal = math.clamp(pedal + (wanted - now) * 0.35 * deltaTime, 0, 1)
			go = math.clamp(pedal + (wanted - now) * 0.12, 0, 1)
		end
		local slow = if now > wanted + math.min(wanted / 2, 10) then 0.7 else 0
		Car.press({
			Throttle = if isReverse then slow else go,
			Brake = if isReverse then go else slow,
			Left = math.max(steer, 0),
			Right = math.max(-steer, 0),
		})
	end
	touch:Disconnect()
	return seen
end

function Car.line(path: { Point }, from: Vector3, to: Vector3, wanted: number)
	local steps = math.ceil((to - from).Magnitude / 2)
	for step = 0, steps - 1 do
		table.insert(path, { at = from:Lerp(to, step / steps), speed = wanted })
	end
end

-- A half circle around (x, z), from its low-Z end to its high-Z end. `side` is 1 to the east.
function Car.arc(path: { Point }, x: number, z: number, side: number, radius: number, speed: number)
	local steps = math.ceil(math.pi * radius / 2)
	for step = 0, steps - 1 do
		local angle = math.pi * step / steps
		local at = Vector3.new(x + side * math.sin(angle) * radius, 0, z - math.cos(angle) * radius)
		table.insert(path, { at = at, speed = speed })
	end
end

return Car
