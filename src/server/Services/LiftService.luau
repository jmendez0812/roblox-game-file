-- One server lease per occupied bay. Only this service moves a stationary car.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Rig = require("./LiftRig")
local Plan = require(RS.Shared.Config.ServicePlan)
local Workshop = require(RS.Shared.Config.Workshop)
local Appearance = require(RS.Shared.Vehicles.VehicleAppearance)
local Rules = require(RS.Shared.Vehicles.BuildRules)
local Types = require(RS.Shared.Types)
local Cargo = require("./PartsCargo")
local Lift = {}
type Hardware = typeof(Rig.new(nil :: any))
type Lease = {
	player: Player,
	car: Model,
	rig: Hardware,
	height: number,
	epoch: number,
	busy: boolean,
	collision: boolean,
	actor: BasePart?,
	start: CFrame?,
	character: Model?,
}
local rigs: { [BasePart]: Hardware } = {}
local owners: { [Player]: Lease } = {}
local up = Vector3.yAxis

local function state(l: Lease, s: string)
	l.rig.state(s, not l.busy)
	l.car:SetAttribute("LiftState", s)
end

-- If a bystander is underneath at landing, restore solid collision only once
-- they are clear. An older task must never touch a later lift cycle.
local function land(l: Lease, root: BasePart)
	if not l.collision then
		return
	end
	local epoch = l.epoch
	local function occupied()
		local half = root.Size * 0.5 + Vector3.new(1.6, 3, 1.6)
		for _, p in Players:GetPlayers() do
			local actor = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if actor and actor:IsA("BasePart") then
				local delta = root.CFrame:PointToObjectSpace(actor.Position):Abs()
				if delta.X < half.X and delta.Y < half.Y and delta.Z < half.Z then
					return true
				end
			end
		end
		return false
	end
	task.spawn(function()
		while owners[l.player] == l and l.epoch == epoch and root.Parent do
			if not occupied() then
				root.CanCollide = true
				return
			end
			task.wait(0.2)
		end
	end)
end

local function place(l: Lease, h: number)
	local car = l.car
	local root = car.PrimaryPart
	if not root or not root.Anchored then
		error("Vehicle no longer secured")
	end
	-- No avatar is carried or trapped by the non-simulated sweep.
	root.CanCollide = false
	car:PivotTo(l.rig.base + up * h)
	l.rig.move(h)
	l.height = h
	if h == 0 and not l.busy then
		land(l, root)
	end
end

local function clearPose(l: Lease)
	local ch = l.character
	if ch then
		ch:SetAttribute("FittingAt", nil)
		ch:SetAttribute("SprayColor", nil)
		ch:SetAttribute("WorkKind", nil)
		ch:SetAttribute("WorkTarget", nil)
		ch:SetAttribute("WorkMount", nil)
	end
end
local function releaseActor(l: Lease)
	clearPose(l)
	local actor = l.actor
	if actor and actor.Parent then
		if l.start then
			actor.CFrame = l.start
		end
		actor.Anchored = false
	end
	l.actor = nil
	l.character = nil
	l.start = nil
end

function Lift.reset(player: Player)
	local l = owners[player]
	if not l then
		return
	end
	l.epoch += 1
	l.busy = false
	releaseActor(l)
	l.car:SetAttribute("Servicing", nil)
	if l.car.PrimaryPart and l.car.PrimaryPart.Anchored then
		place(l, 0)
	else
		l.rig.move(0)
		l.height = 0
	end
	state(l, "Lowered")
end

function Lift.detach(player: Player)
	local l = owners[player]
	if not l then
		return
	end
	Lift.reset(player)
	owners[player] = nil
	l.rig.state("Lowered", false)
	l.rig.frame:SetAttribute("OwnerUserId", nil)
	l.rig.align(nil)
end
function Lift.attach(player: Player, bay: BasePart, car: Model)
	local rig = rigs[bay]
	if not rig then
		return
	end
	local root = car.PrimaryPart :: BasePart
	local l: Lease = {
		player = player,
		car = car,
		rig = rig,
		height = 0,
		epoch = 0,
		busy = false,
		collision = root.CanCollide,
		actor = nil,
		start = nil,
		character = nil,
	}
	owners[player] = l
	rig.align(car)
	rig.frame:SetAttribute("OwnerUserId", player.UserId)
	rig.prompt.ObjectText = string.format(
		"Bay %02d  /  %s",
		tonumber(car:GetAttribute("BayNumber")) or 0,
		player.DisplayName
	)
	state(l, "Lowered")
end

function Lift.locked(player: Player): boolean
	local l = owners[player]
	return l ~= nil and (l.busy or l.height > 0)
end

local function living(l: Lease): BasePart?
	local character = l.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not humanoid
		or humanoid.Health <= 0
		or humanoid.SeatPart
		or not root
		or not root:IsA("BasePart")
		or l.player:GetAttribute("MatchId")
		or l.player.Parent ~= Players
		or not l.car.Parent
		or not l.car:GetAttribute("IsInBay")
		or not l.car.PrimaryPart
		or not l.car.PrimaryPart.Anchored
	then
		return nil
	end
	return root
end

local function valid(l: Lease, epoch: number): boolean
	if owners[l.player] ~= l or l.epoch ~= epoch then
		return false
	end
	local root = living(l)
	return root ~= nil
		and (not l.actor or root == l.actor)
		and (root.Position - l.rig.base.Position).Magnitude < 22
end

local function move(l: Lease, epoch: number, target: number): boolean
	local from = l.height
	if from == target then
		return valid(l, epoch)
	end
	state(l, if target > from then "Raising" else "Lowering")
	local duration = math.max(0.68, math.abs(target - from) / Plan.speed)
	local elapsed = 0
	while elapsed < duration do
		elapsed += Run.Heartbeat:Wait()
		if not valid(l, epoch) then
			return false
		end
		local t = math.min(1, elapsed / duration)
		place(l, if t == 1 then target else from + (target - from) * t * t * (3 - 2 * t))
	end
	state(l, if target == 0 then "Lowered" else "Raised")
	return true
end

-- All yielding paths check identity, including the delayed automatic return.
local function run(l: Lease, work: (number) -> boolean): boolean
	l.busy = true
	l.epoch += 1
	local epoch = l.epoch
	l.rig.prompt.Enabled = false
	local ok, done = pcall(work, epoch)
	if owners[l.player] ~= l or l.epoch ~= epoch then
		return false
	end
	if not ok then
		warn("[Lift]", done)
	end
	if not ok or not done then
		Lift.reset(l.player)
		return false
	end
	releaseActor(l)
	l.busy = false
	l.car:SetAttribute("Servicing", nil)
	if l.height == 0 then
		place(l, 0)
		state(l, "Lowered")
	else
		state(l, "Raised")
		task.delay(Plan.manualTimeout, function()
			if owners[l.player] == l and l.epoch == epoch then
				run(l, function(id)
					return move(l, id, 0)
				end)
			end
		end)
	end
	return true
end

function Lift.toggle(player: Player, bay: BasePart): boolean
	local l = owners[player]
	if not l or l.busy or rigs[bay] ~= l.rig then
		return false
	end
	local root = living(l)
	local panel = l.rig.prompt.Parent :: BasePart
	if not root or (root.Position - panel.Position).Magnitude > 7.5 then
		return false
	end
	return run(l, function(epoch)
		return move(l, epoch, if l.height > 0 then 0 else Plan.fullHeight)
	end)
end

function Lift.init(bays: { BasePart })
	for _, bay in bays do
		local rig = Rig.new(bay)
		rigs[bay] = rig
		rig.prompt.Triggered:Connect(function(player)
			Lift.toggle(player, bay)
		end)
	end
	local function watch(p: Player)
		p.CharacterRemoving:Connect(function()
			Lift.reset(p)
		end)
		p:GetAttributeChangedSignal("MatchId"):Connect(function()
			if p:GetAttribute("MatchId") then
				Lift.reset(p)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

local function position(l: Lease, step: Plan.Step)
	local car = l.car
	local ch = l.character :: Model
	local actor = l.actor :: BasePart
	local humanoid = ch:FindFirstChildOfClass("Humanoid") :: Humanoid
	local hip = actor.Size.Y / 2 + humanoid.HipHeight
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		hip += 2
	end
	local main = car.PrimaryPart :: BasePart
	local base = l.rig.base
	local mount = main:FindFirstChild(step.mount)
	local attach = if mount and mount:IsA("Attachment") then mount.WorldPosition else main.Position
	local point = base:PointToObjectSpace(attach)
	local width = main.Size.X / 2
	local length = main.Size.Z / 2
	local target = point
	local outward = Vector3.xAxis
	local reach = math.clamp(hip * 0.91, 2.25, 3.35)
	if step.side == "rear" or step.side == "front" then
		local s = if step.side == "rear" then 1 else -1
		outward = Vector3.zAxis * s
		target = Vector3.new(point.X, point.Y, s * math.max(length - 0.4, math.abs(point.Z)))
		if step.kind == "Exhaust" then
			reach = 2.05
		end
	elseif step.side == "panel" then
		target = Vector3.new(width, 2, -2.55)
	else
		local z = if math.abs(point.Z) < 2 then 2.85 else point.Z
		target = Vector3.new(width, point.Y + (if step.kind == "Suspension" then 0.44 else 0), z)
	end
	if step.kind == "Wheels" or step.kind == "Suspension" then
		reach += 0.3
	end
	local foot = target + outward * reach
	local where = base:PointToWorldSpace(Vector3.new(foot.X, hip + 0.05 - base.Position.Y, foot.Z))
	-- Center the working hand over the fastener instead of the avatar's sternum.
	local stance = CFrame.lookAt(where, where - base:VectorToWorldSpace(outward))
	local lateral = if step.kind == "Paint" then 0.45 else 0.93
	actor.CFrame = stance * CFrame.new(-lateral * math.clamp(actor.Size.X / 2, 0.65, 1.25), 0, 0)
	ch:SetAttribute("WorkTarget", base:PointToWorldSpace(target))
	ch:SetAttribute("WorkMount", step.mount)
	ch:SetAttribute("WorkKind", step.kind)
	ch:SetAttribute("FittingAt", workspace:GetServerTimeNow())
end

function Lift.fit(
	player: Player,
	car: unknown,
	payload: unknown
): Types.RemoteResult<Types.VehicleBuild>
	local l = owners[player]
	if not l or l.busy or typeof(car) ~= "Instance" or l.car ~= car then
		return { ok = false, error = "Unavailable" }
	end
	local root = living(l)
	local ch = player.Character
	local cases = ch and ch:FindFirstChild("WorkshopCargo")
	if
		not root
		or root.Anchored
		or not cases
		or not ch
		or (root.Position - l.rig.base.Position).Magnitude > 14
	then
		return { ok = false, error = "OutOfRange" }
	end
	local definition = Appearance.getDefinition(l.car)
	local before = Appearance.read(l.car)
	if not definition or not before then
		return { ok = false, error = "InvalidVehicle" }
	end
	local parsed = Rules.parse(payload, definition)
	if not parsed.ok then
		return parsed
	end
	local build = parsed.value
	local steps = Plan.steps(before, build)
	if #steps == 0 then
		return { ok = false, error = "NoChanges" }
	end
	for _, id in Workshop.route(before, build) do
		if not cases:FindFirstChild(id) then
			return { ok = false, error = "MissingCase" }
		end
	end
	local success = run(l, function(epoch)
		l.character = ch
		l.actor = root
		l.start = root.CFrame
		root.Anchored = true
		l.car:SetAttribute("Servicing", true)
		ch:SetAttribute("HoldingTablet", nil)
		ch:SetAttribute("SprayColor", Color3.fromHex(build.paint.colorHex))
		local safe = l.rig.base * CFrame.new(7, root.Position.Y - l.rig.base.Position.Y, -7)
		for _, step in steps do
			root.CFrame = safe
			if not move(l, epoch, step.height) then
				return false
			end
			position(l, step)
			task.wait(Plan.duration)
			if not valid(l, epoch) then
				return false
			end
			clearPose(l)
		end
		root.CFrame = safe
		if not move(l, epoch, 0) then
			return false
		end
		Appearance.apply(l.car, build)
		Cargo.clear(player)
		return true
	end)
	return if success then parsed else { ok = false, error = "Interrupted" }
end
return Lift
