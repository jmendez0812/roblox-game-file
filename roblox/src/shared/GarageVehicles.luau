--!strict
--[[
	GarageVehicles — player car spawn pads, hero show cars, drive-out routes.

	Spawn pads (GarageLayout.carSpawns, ANC_CarSpawn_* in the .glb): every lobby
	slot WITHOUT a hero car. position = the lift deck the wheels sit on, forward =
	car nose, pointing at the drive aisle; a free envelope of carSpawnEnvelope
	{w, h, l} studs is guaranteed above it (validator). Teal floor brackets +
	"CAR SPAWN NN" floor labels mark them.

	Hero cars (props with hero = "removable"): static show cars on 4 lobby lifts,
	the alignment rack and the dyno rollers. Hide one to free its spot for players.

		local V = require(game.ReplicatedStorage.Garage.GarageVehicles)
		local pad = V.freePad(garage)                       -- first pad with no car on it
		V.placeCar(garage, myCarModel, pad.name)            -- wheels on the deck, nose to the aisle
		V.setHeroCar(garage, "PRP_Exhaust_HeroSupercarLime_01", false)  -- free the dyno
		local route = V.exitRoute(garage, pad.name)          -- { Vector3 } to the track gate

	Cars are positioned by their bounding box: the model's pivot must face the
	car's nose (LookVector = forward), as in most Roblox car kits.
]]

local ServerStorage = game:GetService("ServerStorage")
local Layout = require(script.Parent.GarageLayout)

local GarageVehicles = {}

export type Pad = { name: string, slot: string, cframe: CFrame, deck: number }

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

function GarageVehicles.pads(garage: Model): { Pad }
	local origin = garage:GetPivot()
	local out: { Pad } = {}
	for _, s in (Layout :: any).carSpawns or {} do
		local pos = v3(s.position)
		table.insert(out, {
			name = s.name,
			slot = s.slot,
			cframe = origin * CFrame.lookAt(pos, pos + v3(s.forward)),
			deck = s.deck,
		})
	end
	return out
end

function GarageVehicles.pad(garage: Model, name: string): Pad
	for _, p in GarageVehicles.pads(garage) do
		if p.name == name or p.name == "ANC_CarSpawn_" .. name then
			return p
		end
	end
	error("Unknown spawn pad: " .. name)
end

-- Parts (outside the garage model) inside the pad's car envelope = occupied.
function GarageVehicles.isFree(garage: Model, pad: Pad): boolean
	local env = v3((Layout :: any).carSpawnEnvelope or { 7, 5, 16 })
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { garage }
	local hits = workspace:GetPartBoundsInBox(pad.cframe * CFrame.new(0, env.Y / 2 + 0.4, 0), env, params)
	for _, h in hits do
		if h.CanCollide and not h:IsDescendantOf(garage) then
			return false
		end
	end
	return true
end

function GarageVehicles.freePad(garage: Model): Pad?
	for _, p in GarageVehicles.pads(garage) do
		if GarageVehicles.isFree(garage, p) then
			return p
		end
	end
	return nil
end

-- Put a car model on a pad: bounding box bottom on the deck, nose along pad forward.
function GarageVehicles.placeCar(garage: Model, car: Model, padName: string): CFrame
	local pad = GarageVehicles.pad(garage, padName)
	local pivot = car:GetPivot()
	local bbCF, bbSize = car:GetBoundingBox()
	-- GetBoundingBox is oriented like the model's pivot, so this keeps the nose on
	-- pad forward and the box bottom 0.05 above the deck
	local rel = bbCF:ToObjectSpace(pivot)
	local target = pad.cframe * CFrame.new(0, bbSize.Y / 2 + 0.05, 0) * rel
	car:PivotTo(target)
	car:SetAttribute("GaragePad", pad.name)
	return target
end

-- Hero show cars: hidden ones are parked in ServerStorage.GarageHeroCars (with their COL_ proxy).
function GarageVehicles.heroCars(): { any }
	local out = {}
	for _, pr in (Layout :: any).props or {} do
		if pr.hero then
			table.insert(out, pr)
		end
	end
	return out
end

function GarageVehicles.setHeroCar(garage: Model, name: string, visible: boolean)
	local store = ServerStorage:FindFirstChild("GarageHeroCars")
	if not store then
		store = Instance.new("Folder")
		store.Name = "GarageHeroCars"
		store.Parent = ServerStorage
	end
	local proxyName = "COL_" .. string.sub(name, 5)
	for _, n in { name, proxyName } do
		if visible then
			local obj = (store :: Folder):FindFirstChild(n)
			if obj then
				local home = obj:GetAttribute("GarageParent")
				local parent = if typeof(home) == "string" then garage:FindFirstChild(home, true) else nil
				obj.Parent = parent or garage
			end
		else
			local obj = garage:FindFirstChild(n, true)
			if obj and obj.Parent then
				obj:SetAttribute("GarageParent", obj.Parent.Name)
				obj.Parent = store
			end
		end
	end
end

function GarageVehicles.setAllHeroCars(garage: Model, visible: boolean)
	for _, pr in GarageVehicles.heroCars() do
		GarageVehicles.setHeroCar(garage, pr.name, visible)
	end
end

-- Waypoints (world) from a pad to the track gate: off the lift into the drive
-- aisle, up the aisle to the nearest track-exit door, through it to TrackLink.
function GarageVehicles.exitRoute(garage: Model, padName: string): { Vector3 }
	local origin = garage:GetPivot()
	local pad = GarageVehicles.pad(garage, padName)
	local lp = origin:ToObjectSpace(pad.cframe)
	local start = lp.Position
	local aisle = start + lp.LookVector * 14 -- clear of the lift ramps, in the aisle
	local best: any = nil
	for _, o in Layout.openings do
		if o.kind == "track_exit" then
			if not best or math.abs(o.position[1] - aisle.X) < math.abs(best.position[1] - aisle.X) then
				best = o
			end
		end
	end
	local pts = { start, Vector3.new(aisle.X, 0, aisle.Z) }
	if best then
		local door = v3(best.position)
		local fwd = v3(best.forward)
		table.insert(pts, Vector3.new(door.X, 0, door.Z) - fwd * 16) -- line up with the door
		table.insert(pts, Vector3.new(door.X, 0, door.Z) + fwd * 6)
	end
	local link = Layout.anchors.TrackLink
	if link then
		table.insert(pts, v3(link.position))
	end
	local out = {}
	for i, p in pts do
		out[i] = origin * p
	end
	return out
end

return GarageVehicles
