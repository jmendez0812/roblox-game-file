--[[
	Decides who drives. It seats and unseats drivers, hands over and takes back control of a car's
	physics, resets cars, and checks that a driven car moves plausibly.

	While driving, the owner's client runs VehicleSimulator, so steering answers at once. That
	client therefore controls where its car is, and nothing that matters may depend on it: see
	docs/NETWORKING_SECURITY.md. An empty car is simulated here until it stops, then anchored.

	The attribute DriverUserId on the car tells every client who is driving it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Constants = require(Shared.Constants)
local DriveRules = require(Shared.Driving.DriveRules)
local DrivingConfig = require(Shared.Config.DrivingConfig)
local HandlingConfig = require(Shared.Config.HandlingConfig)
local ModelContract = require(Shared.Vehicles.ModelContract)
local TuningRules = require(Shared.DevTools.TuningRules)
local Types = require(Shared.Types)
local VehicleSimulator = require(Shared.Driving.VehicleSimulator)
local Chassis = require("../Vehicles/Chassis")
local DriveSurfaces = require("../Vehicles/DriveSurfaces")
local RemoteRegistry = require("../Network/RemoteRegistry")

type Car = {
	model: Model,
	definition: Types.VehicleDefinition,
	handling: Types.HandlingDefinition,
	chassis: Chassis.Chassis,
	driver: Humanoid?,
	isBusy: boolean, -- mid-handover, so other requests must wait
	appearance: { [Instance]: number }, -- the driver's own transparencies
	lastPosition: Vector3?,
	suspicion: number,
}
type Coast = { simulator: VehicleSimulator.Simulator, time: number }

local PARKING_BRAKE: VehicleSimulator.Input =
	{ throttle = 0, brake = 0, steer = 0, handbrake = true }

local cars: { [Player]: Car } = {}
local coasting: { [Car]: Coast } = {}
local coastConnection: RBXScriptConnection? = nil
local bounds: DriveRules.Bounds
local resetPoints: { CFrame } = {}

local DrivingService = {}

-- The area cars may be in: the garage and the test track, with some room around them.
local function measureWorld()
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, area in { Workspace.Garage, Workspace.TestTrack } do
		local frame, size = area:GetBoundingBox()
		-- The box is turned with the model's pivot, so find how far it reaches along the world's axes.
		local reach = (frame.RightVector * size.X):Abs()
			+ (frame.UpVector * size.Y):Abs()
			+ (frame.LookVector * size.Z):Abs()
		low = low:Min(frame.Position - reach / 2)
		high = high:Max(frame.Position + reach / 2)
	end
	local margin = DrivingConfig.worldMargin
	bounds = {
		minX = low.X - margin,
		maxX = high.X + margin,
		minY = low.Y - margin,
		maxY = high.Y + margin,
		minZ = low.Z - margin,
		maxZ = high.Z + margin,
	}
	for _, point in Workspace.TestTrack.ResetPoints:GetChildren() do
		table.insert(resetPoints, (point :: BasePart).CFrame)
	end
end

local function isInWorld(position: Vector3): boolean
	return DriveRules.isInside(bounds, position.X, position.Y, position.Z)
end

local function castAtWorld(origin: Vector3, direction: Vector3): RaycastResult?
	local parameters = RaycastParams.new()
	parameters.FilterType = Enum.RaycastFilterType.Include
	parameters.FilterDescendantsInstances = { Workspace.Garage, Workspace.TestTrack }
	parameters.RespectCanCollide = true
	return Workspace:Raycast(origin, direction, parameters)
end

local function groundBelow(position: Vector3, depth: number): RaycastResult?
	return castAtWorld(position, Vector3.new(0, -depth, 0))
end

-- Whether the world, other cars, and other players leave this box empty.
local function isClear(car: Car, frame: CFrame, size: Vector3): boolean
	local solids: { Instance } = { Workspace.Garage, Workspace.TestTrack }
	for _, vehicle in Workspace[Constants.VEHICLES_FOLDER_NAME]:GetChildren() do
		if vehicle ~= car.model then
			table.insert(solids, vehicle)
		end
	end
	local parameters = OverlapParams.new()
	parameters.FilterType = Enum.RaycastFilterType.Include
	parameters.FilterDescendantsInstances = solids
	parameters.RespectCanCollide = true
	parameters.MaxParts = 1
	if #Workspace:GetPartBoundsInBox(frame, size, parameters) > 0 then
		return false
	end

	local ownCharacter = car.driver and car.driver.Parent
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character ~= ownCharacter then
			table.insert(characters, character)
		end
	end
	if #characters == 0 then
		return true
	end

	local characterParameters = OverlapParams.new()
	characterParameters.FilterType = Enum.RaycastFilterType.Include
	characterParameters.FilterDescendantsInstances = characters
	characterParameters.RespectCanCollide = false
	characterParameters.MaxParts = 1
	return #Workspace:GetPartBoundsInBox(frame, size, characterParameters) == 0
end

-- `direction` without its vertical part, or `fallback` if that leaves nothing useful.
local function flatten(direction: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	return if flat.Magnitude > 0.2 then flat.Unit else fallback
end

local function stopCoasting(car: Car)
	coasting[car] = nil
	if next(coasting) == nil and coastConnection then
		coastConnection:Disconnect()
		coastConnection = nil
	end
end

local function anchor(car: Car)
	stopCoasting(car)
	local root = car.chassis.root
	if not root.Anchored then
		root:SetNetworkOwner(nil)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.Anchored = true
end

local function stepCoasting(deltaTime: number)
	for car, coast in coasting do
		local root = car.chassis.root
		if not root:IsDescendantOf(Workspace) then
			stopCoasting(car)
			continue
		end
		coast.time += deltaTime
		coast.simulator.step(PARKING_BRAKE, deltaTime)
		local isStill = DriveRules.groundSpeed(root.AssemblyLinearVelocity)
				< DrivingConfig.parkedSpeed
			and coast.simulator.groundedWheels > 0
		if
			(isStill and coast.time > DrivingConfig.minSettleSeconds)
			or coast.time > DrivingConfig.maxCoastSeconds
		then
			anchor(car)
		end
	end
end

-- Rolls an empty car to a stop with the parking brake on.
local function startCoasting(car: Car)
	coasting[car] = {
		simulator = VehicleSimulator.new(car.model, car.definition, car.handling, {}),
		time = 0,
	}
	coastConnection = coastConnection or RunService.PreSimulation:Connect(stepCoasting)
end

-- The car has no visible interior, so a driver would stick out of the roof.
local function hideDriver(car: Car, character: Model)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			local visible: any = item
			car.appearance[item] = visible.Transparency
			visible.Transparency = 1
		end
	end
end

local function showDriver(car: Car)
	for item, transparency in car.appearance do
		(item :: any).Transparency = transparency
	end
	table.clear(car.appearance)
end

-- Takes the car back from its driver, however they left it.
local function release(car: Car)
	if not car.driver then
		return
	end
	car.driver = nil
	showDriver(car)
	local model = car.model
	if not model:IsDescendantOf(Workspace) then
		return
	end
	model:SetAttribute(Constants.DRIVER_ATTRIBUTE, nil)
	car.chassis.prompt.Enabled = true
	car.chassis.headlight.Enabled = false
	if not car.chassis.root.Anchored then
		car.chassis.root:SetNetworkOwner(nil)
		startCoasting(car)
	end
end

-- Whether the car fits with its pivot here. The bottom of the body is left out, because it may
-- sit low over a crest.
local function fits(car: Car, pivot: CFrame): boolean
	local size = car.chassis.root.Size
	local low, high = DrivingConfig.resetClearance, size.Y + 1
	local box = Vector3.new(size.X, high - low, size.Z)
	return isClear(car, pivot * CFrame.new(0, (low + high) / 2, 0), box)
end

type Span = { low: number, high: number }

-- How far a car at `pivot` must be lifted for its wheels to stand on what is under them, which can be
-- a lift with a gap under the car's middle. Returns nil where it would lean or hang: with a wheel on
-- the edge of a lift, or with only its middle on something.
local function riseUnderWheels(car: Car, pivot: CFrame): number?
	local root = car.chassis.root
	local rootAt = car.model:GetPivot():ToObjectSpace(root.CFrame)
	local reach = DrivingConfig.driveOnHeight
	local front: Span = { low = math.huge, high = -math.huge }
	local rear: Span = { low = math.huge, high = -math.huge }
	for _, name in ModelContract.attachmentsFor("Wheels") do
		local wheel = rootAt * (root:FindFirstChild(name) :: Attachment).Position
		local axle: Span = if wheel.Z < 0 then front else rear
		for aside = -1, 1 do
			local x = wheel.X + aside * DrivingConfig.resetWheelMargin
			local top = pivot * Vector3.new(x, reach, wheel.Z)
			local hit = castAtWorld(top, -pivot.UpVector * reach * 2)
			local height = if hit and hit.Normal.Y > 0.7 then reach - hit.Distance else -reach
			axle.low = math.min(axle.low, height)
			axle.high = math.max(axle.high, height)
		end
	end
	local limit = DrivingConfig.resetMaxLean
	local rise = math.max(front.high, rear.high)
	if front.high - front.low > limit or rear.high - rear.low > limit or rise < -limit then
		return nil
	end
	return math.max(rise, 0)
end

-- The nearest free place to `target`, standing on the ground and facing the same way.
local function findPlace(
	car: Car,
	target: CFrame,
	offsets: { { right: number, forward: number } }
): CFrame?
	if not isInWorld(target.Position) then
		return nil
	end
	local firstResetPoint = resetPoints[1]
	if not firstResetPoint then
		return nil
	end
	local heading = flatten(target.LookVector, firstResetPoint.LookVector)
	local flat = CFrame.lookAlong(target.Position, heading)
	for _, offset in offsets do
		local spot = flat * Vector3.new(offset.right, 3, -offset.forward)
		local ground = groundBelow(spot, DrivingConfig.resetReach)
		if ground and ground.Normal.Y > 0.7 then
			-- Laid along a slope, or the nose would start inside it.
			local along = heading - ground.Normal * heading:Dot(ground.Normal)
			local pivot = CFrame.lookAlong(ground.Position, along, ground.Normal)
			local rise = riseUnderWheels(car, pivot)
			if rise and fits(car, pivot + ground.Normal * rise) then
				return pivot + ground.Normal * rise
			end
		end
	end
	return nil
end

-- Puts the car upright and at rest, close to where it is or in the track's recovery area.
local function placeUpright(car: Car, forceStart: boolean): boolean
	local place = if forceStart
		then nil
		else findPlace(car, car.chassis.root.CFrame, DrivingConfig.resetOffsets)
	if not place then
		for _, point in resetPoints do
			if fits(car, point) then
				place = point
				break
			end
		end
	end
	if not place then
		return false
	end
	anchor(car)
	car.model:PivotTo(place)
	return true
end

local function unseat(car: Car, humanoid: Humanoid)
	humanoid.Sit = false
	local weld = car.chassis.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
end

local function giveControl(player: Player, car: Car)
	stopCoasting(car)
	local root = car.chassis.root
	root.Anchored = false
	root:SetNetworkOwner(player)
	car.lastPosition = nil
	car.suspicion = 0
end

-- The car's prompt fires for anyone near it, so everything is checked here.
local function enter(player: Player, car: Car)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local characterRoot = humanoid and humanoid.RootPart
	if cars[player] ~= car or car.isBusy or car.driver then
		return
	end
	if not character or not humanoid or not characterRoot then
		return
	end
	-- SeatPart can still name a seat the player was put out of, so ask the seat who is in it.
	local seatPart = humanoid.SeatPart :: any
	if humanoid.Health <= 0 or (seatPart and seatPart.Occupant == humanoid) then
		return
	end
	local root = car.chassis.root
	if (characterRoot.Position - root.Position).Magnitude > DrivingConfig.enterDistance then
		return
	end

	car.isBusy = true
	if root.CFrame.UpVector.Y < 0.5 then
		if not placeUpright(car, false) then
			car.isBusy = false
			return
		end
	end
	car.chassis.seat:Sit(humanoid)
	task.wait()
	car.isBusy = false
	if cars[player] ~= car or car.chassis.seat.Occupant ~= humanoid then
		return
	end

	car.driver = humanoid
	car.chassis.prompt.Enabled = false
	car.chassis.headlight.Enabled = true
	hideDriver(car, character)
	giveControl(player, car)
	car.model:SetAttribute(Constants.IN_BAY_ATTRIBUTE, nil)
	car.model:SetAttribute(Constants.DRIVER_ATTRIBUTE, player.UserId)
end

-- Where the driver's character goes when they get out: on the ground, with room to stand, and not
-- through a wall. Beside the driver's door if possible, then anywhere else around the car.
local function findExit(car: Car): CFrame?
	local width = DrivingConfig.standWidth
	local standSize = Vector3.new(width, DrivingConfig.standTall, width)
	local root = car.chassis.root
	local firstResetPoint = resetPoints[1]
	if not firstResetPoint then
		return nil
	end
	local carGround = groundBelow(root.Position + Vector3.yAxis * 2, 12)
	if not carGround then
		return nil
	end
	local heading = flatten(root.CFrame.LookVector, firstResetPoint.LookVector)
	local flat = CFrame.lookAlong(root.Position, heading)
	local side = root.Size.X / 2 + DrivingConfig.exitGap
	local far = root.Size.Z / 2 + DrivingConfig.exitGap
	local spots = {
		Vector3.new(-side, 0, 0),
		Vector3.new(side, 0, 0),
		Vector3.new(-side, 0, far / 2),
		Vector3.new(side, 0, far / 2),
		Vector3.new(-side, 0, -far / 2),
		Vector3.new(side, 0, -far / 2),
		Vector3.new(0, 0, far),
		Vector3.new(0, 0, -far),
	}
	for _, spot in spots do
		local candidate = flat * spot
		-- Probe from the car's ground level. Probing from the roof height can mistake a barrier top
		-- for ground and place the character above the wall.
		local probe = Vector3.new(
			candidate.X,
			carGround.Position.Y + DrivingConfig.maxExitStepUp,
			candidate.Z
		)
		local ground = groundBelow(probe, 12)
		if not ground or ground.Normal.Y < 0.7 then
			continue
		end
		local feet = ground.Position
		local stand = CFrame.lookAlong(feet + Vector3.yAxis * DrivingConfig.standHeight, heading)
		local isBlocked = castAtWorld(root.Position, feet + Vector3.yAxis * 1.5 - root.Position)
		if not isBlocked and isClear(car, stand, standSize) then
			return stand
		end
	end
	return nil
end

-- Gets the driver out and answers with where they should stand. Their own client moves them there,
-- because it controls their character: a move made here is overruled by that client, which has
-- already pushed the character up out of the car's solid body.
function DrivingService.leave(player: Player): Types.RemoteResult<Types.ExitSpot>
	local car = cars[player]
	local driver = car and car.driver
	if not car or not driver or car.isBusy then
		return { ok = false, error = "NotDriving" }
	end

	car.isBusy = true
	local root = car.chassis.root
	local velocity = root.AssemblyLinearVelocity
	local angularVelocity = root.AssemblyAngularVelocity
	if velocity.Magnitude > DrivingConfig.maxExitSpeed then
		car.isBusy = false
		return { ok = false, error = "TooFast" }
	end

	-- Take physics away from the client before yielding. The car stays fixed while the seat and
	-- surrounding-player state replicate, then the exit is selected from the current transform.
	anchor(car)
	task.wait()
	if
		cars[player] ~= car
		or car.driver ~= driver
		or player.Parent ~= Players
		or player.Character ~= driver.Parent
		or driver.Health <= 0
		or car.chassis.seat.Occupant ~= driver
	then
		local occupant = car.chassis.seat.Occupant
		if occupant and occupant ~= driver then
			unseat(car, occupant)
		end
		release(car)
		root.Anchored = false
		if root:IsDescendantOf(Workspace) then
			root:SetNetworkOwner(nil)
			startCoasting(car)
		end
		car.isBusy = false
		return { ok = false, error = "NotDriving" }
	end

	local exit = findExit(car)
	if not exit then
		root.Anchored = false
		root.AssemblyLinearVelocity = velocity
		root.AssemblyAngularVelocity = angularVelocity
		root:SetNetworkOwner(player)
		car.lastPosition = nil
		car.suspicion = 0
		car.isBusy = false
		return { ok = false, error = "NoRoom" }
	end

	unseat(car, driver)
	root.Anchored = false
	-- `anchor` already transferred ownership to the server. Releasing now lets the empty car coast
	-- without allowing the former driver's client to keep steering during the handoff.
	release(car)
	car.isBusy = false
	local position, facing = exit.Position, exit.LookVector
	return {
		ok = true,
		value = {
			x = position.X,
			y = position.Y,
			z = position.Z,
			facingX = facing.X,
			facingZ = facing.Z,
		},
	}
end

-- Holds a car that was just moved until its driver's client has seen the new place, then gives it
-- back. `velocity` sets it rolling again.
local function returnToDriver(player: Player, car: Car, velocity: Vector3?)
	-- Scale the replication hold to the driver's round-trip latency so its client does not resume
	-- physics from a stale pre-reset transform. The configured cap prevents a delayed client from
	-- keeping its own car locked for an unbounded time.
	local holdSeconds = DriveRules.resetHoldSeconds(
		player:GetNetworkPing(),
		DrivingConfig.resetHoldBaseSeconds,
		DrivingConfig.resetHoldPingMultiplier,
		DrivingConfig.resetHoldMaxSeconds
	)
	task.wait(holdSeconds)
	car.isBusy = false
	if cars[player] == car and car.driver then
		if car.chassis.seat.Occupant == car.driver then
			if velocity then
				car.chassis.root.Anchored = false
				car.chassis.root.AssemblyLinearVelocity = velocity
			end
			giveControl(player, car)
		else
			release(car)
		end
	end
end

-- Puts the caller's own car upright and at rest, then gives it back.
function DrivingService.reset(player: Player, forceStart: boolean?): Types.RemoteResult<boolean>
	local car = cars[player]
	if not car or not car.driver or car.isBusy then
		return { ok = false, error = "NotDriving" }
	end
	car.isBusy = true
	if not placeUpright(car, forceStart == true) then
		-- Freeze the car where it is. Never push it into a blocked recovery point; the driver can
		-- retry after a recovery slot clears.
		anchor(car)
		car.isBusy = false
		return { ok = false, error = "NoResetSpace" }
	end
	returnToDriver(player, car, nil)
	return { ok = true, value = true }
end

-- Moves the player's car to the nearest free place to `target`, whether or not they are driving it.
-- Only developer tools may call this: it skips the checks on how far a car can travel.
function DrivingService.moveTo(
	player: Player,
	target: CFrame,
	offsets: { { right: number, forward: number } },
	keepsSpeed: boolean?
): Types.RemoteResult<boolean>
	local car = cars[player]
	if not car then
		return { ok = false, error = "NoVehicle" }
	end
	if car.isBusy then
		return { ok = false, error = "VehicleInUse" }
	end
	local place = findPlace(car, target, offsets)
	if not place then
		return { ok = false, error = "NoRoom" }
	end
	local speed = car.chassis.root.AssemblyLinearVelocity.Magnitude
	car.isBusy = true
	anchor(car)
	car.model:PivotTo(place)
	car.model:SetAttribute(Constants.IN_BAY_ATTRIBUTE, nil)
	if car.driver then
		returnToDriver(player, car, if keepsSpeed then place.LookVector * speed else nil)
	else
		car.isBusy = false
	end
	return { ok = true, value = true }
end

-- Seats the player in their own car, under the same checks as its prompt.
function DrivingService.enter(player: Player): boolean
	local car = cars[player]
	if car then
		enter(player, car)
	end
	return car ~= nil and car.driver ~= nil
end

-- Reads the car's temporary tuning again, after the developer tools changed its attributes. The
-- speed check uses it too, so a car that was made faster is not taken for a cheat.
function DrivingService.refreshTuning(player: Player)
	local car = cars[player]
	local normal = car and HandlingConfig[car.definition.id]
	if car and normal then
		local model = car.model
		local values = TuningRules.read(function(name)
			return model:GetAttribute(name)
		end)
		car.handling = TuningRules.apply(normal, values)
	end
end

function DrivingService.isDriven(player: Player): boolean
	local car = cars[player]
	return car ~= nil and (car.driver ~= nil or car.isBusy)
end

-- Anchors the player's empty car at `pivot`.
function DrivingService.park(player: Player, pivot: CFrame)
	local car = cars[player]
	if car then
		anchor(car)
		car.model:PivotTo(pivot)
	end
end

-- Makes a newly spawned vehicle drivable by its owner, if it has a handling entry.
function DrivingService.register(player: Player, model: Model, definition: Types.VehicleDefinition)
	local handling = HandlingConfig[definition.id]
	if not handling then
		return
	end
	local car: Car = {
		model = model,
		definition = definition,
		handling = handling,
		chassis = Chassis.build(model, definition, handling),
		driver = nil,
		isBusy = false,
		appearance = {},
		lastPosition = nil,
		suspicion = 0,
	}
	cars[player] = car

	car.chassis.prompt.Triggered:Connect(function(triggeredBy)
		enter(triggeredBy, car)
	end)
	-- Covers every other way out: dying, leaving the game, or a client forcing itself to stand.
	car.chassis.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = car.chassis.seat.Occupant
		if car.isBusy then
			return
		end
		if not occupant then
			release(car)
		elseif occupant ~= car.driver then
			-- Only `enter` may seat someone, so nobody can block or take another player's car.
			unseat(car, occupant)
		end
	end)
end

function DrivingService.unregister(player: Player)
	local car = cars[player]
	if car then
		cars[player] = nil
		release(car)
		stopCoasting(car)
	end
end

-- Puts back a car that left the world, or that moves faster than it could.
local function watch(player: Player, car: Car, seconds: number)
	local position = car.chassis.root.Position
	if not isInWorld(position) then
		DrivingService.reset(player, true)
		return
	end

	local last = car.lastPosition
	car.lastPosition = position
	if not last then
		return
	end
	local displacement = position - last
	if
		DriveRules.isPlausibleMove(
			displacement,
			car.chassis.root.AssemblyLinearVelocity,
			seconds,
			car.handling.engine.maxSpeed,
			DrivingConfig.movementSpeedFactor,
			DrivingConfig.movementSpeedMargin,
			DrivingConfig.movementDistanceSlack,
			DrivingConfig.maxVerticalSpeed,
			DrivingConfig.verticalDistanceSlack
		)
	then
		car.suspicion = math.max(car.suspicion - 0.25, 0)
		return
	end
	-- One jump can be a lag spike. Several in a row are not.
	car.suspicion += 1
	if car.suspicion >= DrivingConfig.maxSuspicion then
		warn(`[DrivingService] {player.Name}'s car moved implausibly in {seconds} s`)
		DrivingService.reset(player, true)
	end
end

function DrivingService.start()
	measureWorld()
	DriveSurfaces.start()
	RemoteRegistry.bind("LeaveVehicle", function(player)
		return DrivingService.leave(player)
	end)
	RemoteRegistry.bind("ResetVehicle", function(player)
		return DrivingService.reset(player)
	end)

	task.spawn(function()
		while true do
			local seconds = task.wait(DrivingConfig.checkSeconds)
			for player, car in cars do
				if car.driver and not car.isBusy and player.Parent == Players then
					task.spawn(watch, player, car, seconds)
				end
			end
		end
	end)
end

return DrivingService
