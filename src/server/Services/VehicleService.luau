--[[
	Owns every vehicle in the world: spawning, ownership, appearance and cleanup.

	Each player may have one vehicle out, with a garage bay reserved for it. VehicleAccess
	decides which vehicles they may use. DrivingService handles driving it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local BuildRules = require(Shared.Vehicles.BuildRules)
local Constants = require(Shared.Constants)
local ModelContract = require(Shared.Vehicles.ModelContract)
local PartConfig = require(Shared.Config.PartConfig)
local Types = require(Shared.Types)
local VehicleAccess = require(Shared.Vehicles.VehicleAccess)
local VehicleAppearance = require(Shared.Vehicles.VehicleAppearance)
local VehicleConfig = require(Shared.Config.VehicleConfig)
local DrivingConfig = require(Shared.Config.DrivingConfig)
local DrivingService = require("./DrivingService")
local Lift = require("./LiftService")
local Station = require("./BayStation")
local PartsCargo = require("./PartsCargo")
local RemoteRegistry = require("../Network/RemoteRegistry")

export type ActiveVehicle = {
	model: Model,
	bay: BasePart,
	definition: Types.VehicleDefinition,
	release: () -> (),
}

local vehiclesFolder = Workspace:WaitForChild(Constants.VEHICLES_FOLDER_NAME)

local baseModels: { [string]: Model } = {}
local bays: { BasePart } = {}
local active: { [Player]: ActiveVehicle } = {}

local VehicleService = {}

-- Finds the base models that exist and follow the contract. Others cannot be spawned.
local function loadBaseModels()
	local folder = ServerStorage.Assets:FindFirstChild("Vehicles")
	for id, definition in VehicleConfig do
		local model = folder and folder:FindFirstChild(definition.baseModelName)
		if not model or not model:IsA("Model") then
			print(`[VehicleService] {id} has no model yet and cannot be spawned`)
			continue
		end

		local problems = ModelContract.check(model, definition)
		if #problems > 0 then
			warn(`[VehicleService] {id} is disabled:\n- {table.concat(problems, "\n- ")}`)
			continue
		end
		baseModels[id] = model
	end
end

-- Every part in the catalogue must have a usable model, or fitting it would fail mid-change.
local function checkPartModels()
	local problems: { string } = {}
	for id in PartConfig do
		local model = ReplicatedStorage.PartModels:FindFirstChild(id)
		if not model or not model:IsA("Model") then
			table.insert(problems, `{id} has no model`)
			continue
		end
		for _, problem in ModelContract.checkPart(model) do
			table.insert(problems, `{id}: {problem}`)
		end
	end
	if #problems > 0 then
		error(`[VehicleService] Invalid part models:\n- {table.concat(problems, "\n- ")}`)
	end
end

local function loadBays()
	for _, bay in Workspace.Garage.Bays:GetChildren() do
		if bay:IsA("BasePart") then
			table.insert(bays, bay)
		end
	end
	-- Nearest to where players arrive first, so their car is easy to find.
	local arrival = Workspace.Garage.Spawn.Position
	local function distance(bay: BasePart): number
		return math.round((bay.Position - arrival).Magnitude)
	end
	table.sort(bays, function(a, b)
		if distance(a) ~= distance(b) then
			return distance(a) < distance(b)
		end
		return a.Name < b.Name
	end)
end

local function findFreeBay(): BasePart?
	local occupied: { [BasePart]: boolean } = {}
	for _, vehicle in active do
		occupied[vehicle.bay] = true
	end
	for _, bay in bays do
		if not occupied[bay] then
			return bay
		end
	end
	return nil
end

-- Where a vehicle's pivot goes to stand in a bay.
local function bayPivot(bay: BasePart): CFrame
	return bay.CFrame * CFrame.new(0, bay.Size.Y / 2, 0)
end

function VehicleService.despawn(player: Player)
	PartsCargo.clear(player)
	local vehicle = active[player]
	if vehicle then
		Lift.detach(player)
		vehicle.release()
		active[player] = nil
		if DrivingConfig.enabled then
			DrivingService.unregister(player)
		end
		vehicle.model:Destroy()
	end
end

-- Brings a vehicle out for a player, whether or not they own it. Check that first: a client's
-- request goes through `spawn`.
function VehicleService.bringOut(player: Player, vehicleId: unknown): Types.RemoteResult<boolean>
	if type(vehicleId) ~= "string" then
		return { ok = false, error = "InvalidVehicle" }
	end
	local definition = VehicleConfig[vehicleId]
	if not definition then
		return { ok = false, error = "InvalidVehicle" }
	end
	local baseModel = baseModels[vehicleId]
	if not baseModel then
		return { ok = false, error = "VehicleUnavailable" }
	end
	-- A request can still arrive while its sender is leaving.
	if player.Parent ~= Players then
		return { ok = false, error = "PlayerLeft" }
	end

	if DrivingConfig.enabled and DrivingService.isDriven(player) then
		return { ok = false, error = "VehicleInUse" }
	end
	local current = active[player]
	if current and current.definition == definition then
		Lift.reset(player)
		PartsCargo.clear(player)
		if DrivingConfig.enabled then
			DrivingService.park(player, bayPivot(current.bay))
		else
			current.model:PivotTo(bayPivot(current.bay))
		end
		current.model:SetAttribute(Constants.IN_BAY_ATTRIBUTE, true)
		return { ok = true, value = true }
	end

	VehicleService.despawn(player)
	local bay = findFreeBay()
	if not bay then
		return { ok = false, error = "NoFreeBay" }
	end

	local model = baseModel:Clone()
	model.Name = `{vehicleId}_{player.UserId}`
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("VehicleId", vehicleId)
	model:SetAttribute(Constants.IN_BAY_ATTRIBUTE, true)
	model:PivotTo(bayPivot(bay))
	VehicleAppearance.apply(model, BuildRules.default(definition))
	if DrivingConfig.enabled then
		DrivingService.register(player, model, definition)
	else
		(model.PrimaryPart :: BasePart).Anchored = true
	end

	-- The owner always has their whole car loaded; for others it streams as one unit.
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:AddPersistentPlayer(player)

	active[player] = {
		model = model,
		bay = bay,
		definition = definition,
		release = Station.assign(bay, player, model, definition.displayName),
	}
	model.Parent = vehiclesFolder
	if not DrivingConfig.enabled then
		Lift.attach(player, bay, model)
	end
	return { ok = true, value = true }
end

function VehicleService.spawn(player: Player, vehicleId: unknown): Types.RemoteResult<boolean>
	if player:GetAttribute("MatchId") then
		return { ok = false, error = "InMatch" }
	end
	local definition = if type(vehicleId) == "string" then VehicleConfig[vehicleId] else nil
	if definition and not VehicleAccess.canUse(definition) then
		return { ok = false, error = "NotOwned" }
	end
	if Lift.locked(player) then
		return { ok = false, error = "LiftBusy" }
	end
	return VehicleService.bringOut(player, vehicleId)
end

-- The vehicle the player has out, if any.
function VehicleService.get(player: Player): ActiveVehicle?
	return active[player]
end

-- Replaces the whole build of the caller's own vehicle, or refuses and changes nothing.
function VehicleService.setBuild(
	player: Player,
	value: unknown
): Types.RemoteResult<Types.VehicleBuild>
	local vehicle = active[player]
	if not vehicle then
		return { ok = false, error = "NoVehicle" }
	end
	if DrivingConfig.enabled and DrivingService.isDriven(player) then
		return { ok = false, error = "VehicleInUse" }
	end

	if Lift.locked(player) then
		return { ok = false, error = "LiftBusy" }
	end
	local deadline = player:GetAttribute("BuildDeadline")
	if type(value) == "table" and (value :: any).matchId ~= player:GetAttribute("MatchId") then
		return { ok = false, error = "StaleBuild" }
	end
	if
		player:GetAttribute("MatchId")
		and (not deadline or workspace:GetServerTimeNow() >= deadline)
	then
		return { ok = false, error = "BuildLocked" }
	end
	local result = BuildRules.parse(value, vehicle.definition)
	if result.ok then
		VehicleAppearance.apply(vehicle.model, result.value)
		PartsCargo.clear(player)
	end
	return result
end

function VehicleService.start()
	checkPartModels()
	loadBaseModels()
	loadBays()
	if not DrivingConfig.enabled then
		Lift.init(bays)
	end

	RemoteRegistry.bind("SpawnVehicle", VehicleService.spawn)
	RemoteRegistry.bind("SetBuild", VehicleService.setBuild)
	RemoteRegistry.bind("WorkshopCase", function(player, id, car, draft)
		if id == "Fit" then
			return Lift.fit(player, car, draft)
		end
		if id == "Clear" then
			Lift.reset(player)
		end
		local vehicle = active[player]
		return PartsCargo.request(player, id, vehicle and vehicle.model)
	end)
	Players.PlayerRemoving:Connect(VehicleService.despawn)
end

return VehicleService
