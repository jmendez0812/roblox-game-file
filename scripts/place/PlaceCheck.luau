--[[
	Checks that a built place holds the whole game and that its pieces meet: the lobby's gate on the
	track, and for every car, a clear place to stand on every bay and a clear way out to the track.

	It measures boxes, not physics. Studio still has to show that cars drive well.
]]

local roblox = require("@lune/roblox")

local GameConfig = require("../../src/shared/Config/GameConfig")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")
local VehicleRigs = require("../models/VehicleRigs")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local REQUIRED = {
	"Workspace.Garage.Bays",
	"Workspace.Garage.Site",
	"Workspace.Garage.Spawn",
	"Workspace.Showroom.Spawn",
	"Workspace.Showroom.Bounds",
	"Workspace.Showroom.MenuCamera",
	"Workspace.Showroom.Display.CarMount",
	"ServerStorage.TestTrack.GarageLink",
	"ServerStorage.TestTrack.ResetPoints",
	"ServerStorage.TestTrack.Locations",
	"Workspace.Vehicles",
	"ServerScriptService.Server.ServerBootstrap",
	"ServerScriptService.Server.DevTools.DevToolkit",
	"ServerScriptService.GarageServer.GarageRuntime",
	"ServerStorage.Assets.Vehicles",
	"ReplicatedStorage.Shared",
	"ReplicatedStorage.PartModels",
	"ReplicatedStorage.Garage.GarageLayout",
	"StarterPlayer.StarterPlayerScripts.Client.ClientBootstrap",
	"StarterGui",
	"Lighting",
}
local TOLERANCE = 0.02
-- How far a wheel's ground may be from the bay's height before the car would drop or jump.
local MAX_STEP = 0.2
-- How far out of its bay a car drives before it turns, as GarageVehicles.exitRoute does.
local AISLE_DISTANCE = 14
local SWEEP_STEP = 4
local MARGIN = 0.05

type Box = { frame: any, half: any, name: string }

local PlaceCheck = {}

local function find(game: any, path: string): any
	local instance = game
	for _, name in string.split(path, ".") do
		instance = instance and instance:FindFirstChild(name)
	end
	return instance
end

-- Whether two turned boxes overlap, by looking for a direction that separates them.
local function overlaps(a: Box, b: Box): boolean
	local offset = b.frame.Position - a.frame.Position
	if offset.Magnitude > a.half.Magnitude + b.half.Magnitude then
		return false
	end
	local aAxes = { a.frame.RightVector, a.frame.UpVector, a.frame.LookVector }
	local bAxes = { b.frame.RightVector, b.frame.UpVector, b.frame.LookVector }
	local function reach(box: Box, axes: { any }, axis: any): number
		return math.abs(axes[1]:Dot(axis)) * box.half.X
			+ math.abs(axes[2]:Dot(axis)) * box.half.Y
			+ math.abs(axes[3]:Dot(axis)) * box.half.Z
	end
	local function isSeparated(axis: any): boolean
		return math.abs(offset:Dot(axis)) > reach(a, aAxes, axis) + reach(b, bAxes, axis) - MARGIN
	end
	for _, axis in aAxes do
		if isSeparated(axis) then
			return false
		end
		for _, other in bAxes do
			local cross = axis:Cross(other)
			if cross.Magnitude > 0.001 and isSeparated(cross.Unit) then
				return false
			end
		end
	end
	for _, axis in bAxes do
		if isSeparated(axis) then
			return false
		end
	end
	return true
end

local function collectSolids(world: { any }): { Box }
	local solids: { Box } = {}
	for _, model in world do
		for _, part in model:GetDescendants() do
			-- A loose cone is not a wall.
			if part:IsA("BasePart") and part.CanCollide and part.Anchored then
				table.insert(
					solids,
					{ frame = part.CFrame, half = part.Size / 2, name = part:GetFullName() }
				)
			end
		end
	end
	return solids
end

-- The height of the highest level surface under a point, at or below `from`.
local function groundHeight(solids: { Box }, point: any, from: number): number?
	local best: number? = nil
	for _, solid in solids do
		local frame = solid.frame
		local up = frame.UpVector
		if math.abs(up.Y) > 0.999 then
			local inside = frame:PointToObjectSpace(point)
			local top = frame.Position.Y + solid.half.Y
			if
				math.abs(inside.X) <= solid.half.X
				and math.abs(inside.Z) <= solid.half.Z
				and top <= from
			then
				best = math.max(best or top, top)
			end
		end
	end
	return best
end

local function checkBays(garage: any, track: any, report: (string) -> ())
	local bays = garage.Bays:GetChildren()
	if #bays < GameConfig.match.maxPlayers then
		report(`{#bays} bays are not enough for {GameConfig.match.maxPlayers} players`)
	end
	local solids = collectSolids({ garage, track })
	local origin = garage.WorldPivotData
	local gate = track.GarageLink.CFrame.Position

	local doors: { any } = {}
	for _, name in { "01", "02", "03" } do
		local door = garage:FindFirstChild(`DOR_Lobby_N_TrackExit_{name}_Frame`, true)
		if door then
			local sum, count = Vector3.new(), 0
			for _, part in door:GetChildren() do
				if part:IsA("BasePart") then
					sum += part.CFrame.Position
					count += 1
				end
			end
			table.insert(doors, sum / count)
		end
	end
	if #doors ~= 3 then
		report(`found {#doors} of the 3 track doors`)
		return
	end

	for id, rig in VehicleRigs.rigs do
		if not VehicleConfig[id] then
			continue
		end
		local size = Vector3.new(rig.x[2] - rig.x[1], rig.y[2] - rig.y[1], rig.z[2] - rig.z[1])
		local middle = CFrame.new(
			(rig.x[1] + rig.x[2]) / 2,
			(rig.y[1] + rig.y[2]) / 2,
			(rig.z[1] + rig.z[2]) / 2
		)
		local function blockedBy(pivot: any): string?
			local body = { frame = pivot * middle, half = size / 2, name = id }
			for _, solid in solids do
				if overlaps(body, solid) then
					return solid.name
				end
			end
			return nil
		end
		local function sweep(from: any, to: any): string?
			local run = to - from
			for step = 0, math.ceil(run.Magnitude / SWEEP_STEP) do
				local at = from + run.Unit * math.min(step * SWEEP_STEP, run.Magnitude)
				local blocker = blockedBy(CFrame.lookAt(at, at + run))
				if blocker then
					return blocker
				end
			end
			return nil
		end

		for _, bay in bays do
			local pivot = bay.CFrame * CFrame.new(0, bay.Size.Y / 2, 0)
			local blocker = blockedBy(pivot)
			if blocker then
				report(`{id} on {bay.Name} is blocked by {blocker}`)
			end
			for name, position in rig.attachments do
				if string.match(name, "Wheel$") then
					local wheel = pivot * Vector3.new(position[1], 0, position[3])
					local ground = groundHeight(solids, wheel, pivot.Position.Y + MAX_STEP)
					if not ground or math.abs(ground - pivot.Position.Y) > MAX_STEP then
						report(`{id} on {bay.Name}: {name} has nothing to stand on`)
					end
				end
			end

			if string.match(bay.Name, "Overflow") then
				continue
			end
			-- Off the pad, along the aisle to each door, and out through it.
			local start = pivot.Position
			local aisle = start + pivot.LookVector * AISLE_DISTANCE
			blocker = sweep(start, aisle)
			if blocker then
				report(`{id} cannot leave {bay.Name}: {blocker}`)
			end
		end

		for index, door in doors do
			local floor = origin.Position.Y
			local from = Vector3.new(door.X - 20, floor, door.Z)
			local to = Vector3.new(door.X + 8, floor, door.Z)
			if math.abs(door.Z) > 1 then
				-- A lift stands in front of each outer door, so cars turn in from the aisle between
				-- the lift's corner and the door's post.
				local side = math.sign(door.Z)
				local corner = Vector3.new(door.X - 7, floor, door.Z - side * 10)
				from = corner - Vector3.new(17, 0, side * 17)
				to = corner + Vector3.new(12, 0, side * 12)
			end
			local blocker = sweep(from, to)
			if blocker then
				report(`{id} cannot drive out through track door {index}: {blocker}`)
			end
		end
		local across = Vector3.new(0, 0, 1)
		for _, lane in { -30, 0, 30 } do
			local blocker = sweep(
				gate - Vector3.new(30, 0, 0) + across * lane,
				gate + Vector3.new(12, 0, 0) + across * lane
			)
			if blocker then
				report(`{id} cannot drive through the gate at z {lane}: {blocker}`)
			end
		end
	end
end

-- Returns readable problems; an empty list means the place is ready to open.
function PlaceCheck.check(game: any): { string }
	local problems: { string } = {}
	local function report(problem: string)
		table.insert(problems, problem)
	end

	for _, path in REQUIRED do
		if not find(game, path) then
			report(`{path} is missing`)
		end
	end
	if #problems > 0 then
		return problems
	end

	local workspace = find(game, "Workspace")
	local lobbies = 0
	for _, item in workspace:GetDescendants() do
		if item:IsA("Model") and item:GetAttribute("GarageStage") ~= nil then
			lobbies += 1
		end
	end
	if lobbies ~= 1 then
		report(`{lobbies} garage lobbies in Workspace, expected 1`)
	end

	for _, container in { "ServerScriptService", "ReplicatedStorage" } do
		local seen: { [string]: boolean } = {}
		for _, child in find(game, container):GetChildren() do
			if seen[child.Name] then
				report(`{container} has two children named {child.Name}`)
			end
			seen[child.Name] = true
		end
	end

	local models = find(game, "ServerStorage.Assets.Vehicles")
	for id, vehicle in VehicleConfig do
		if not models:FindFirstChild(vehicle.baseModelName) then
			report(`{id} has no model`)
		end
	end

	local garage = workspace.Garage
	local link = game.ServerStorage.TestTrack.GarageLink
	if garage.WorldPivotData then
		-- The gate is 144 studs in front of the lobby's origin: ANC_TrackLink.
		local gate = garage.WorldPivotData * CFrame.new(0, 0, -144)
		local target = link.CFrame * CFrame.new(0, -link.Size.Y / 2, 0)
		if
			(gate.Position - target.Position).Magnitude > TOLERANCE
			or gate.LookVector:Dot(target.LookVector) < 0.9999
		then
			report(`the lobby's gate is at {gate.Position}, not at GarageLink, {target.Position}`)
		end
	else
		report("the lobby was saved without its pivot")
	end

	-- Meshes are not boxes, so only Studio can check those.
	if garage:GetAttribute("GarageSource") ~= "Mesh" then
		checkBays(garage, game.ServerStorage.TestTrack, report)
	end
	return problems
end

return PlaceCheck
