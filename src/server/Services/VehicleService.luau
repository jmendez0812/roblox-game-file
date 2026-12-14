--[[
	Owns every vehicle in the world: spawning, ownership, appearance and cleanup.

	Each player may have one vehicle out, parked in a garage bay reserved for them. Until
	player profiles exist (Phase 5), only Starter vehicles count as owned.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Constants = require(Shared.Constants)
local ModelContract = require(Shared.Vehicles.ModelContract)
local PaintRules = require(Shared.Vehicles.PaintRules)
local Types = require(Shared.Types)
local VehicleAppearance = require(Shared.Vehicles.VehicleAppearance)
local VehicleConfig = require(Shared.Config.VehicleConfig)
local RemoteRegistry = require("../Network/RemoteRegistry")

type ActiveVehicle = { model: Model, bay: BasePart }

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

local function loadBays()
	for _, bay in Workspace.Garage.Bays:GetChildren() do
		if bay:IsA("BasePart") then
			table.insert(bays, bay)
		end
	end
	table.sort(bays, function(a, b)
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

local function ownsVehicle(definition: Types.VehicleDefinition): boolean
	return definition.unlock.kind == "Starter"
end

function VehicleService.despawn(player: Player)
	local vehicle = active[player]
	if vehicle then
		active[player] = nil
		vehicle.model:Destroy()
	end
end

function VehicleService.spawn(player: Player, vehicleId: unknown): Types.RemoteResult<boolean>
	if type(vehicleId) ~= "string" then
		return { ok = false, error = "InvalidVehicle" }
	end
	local definition = VehicleConfig[vehicleId]
	if not definition then
		return { ok = false, error = "InvalidVehicle" }
	end
	if not ownsVehicle(definition) then
		return { ok = false, error = "NotOwned" }
	end
	local baseModel = baseModels[vehicleId]
	if not baseModel then
		return { ok = false, error = "VehicleUnavailable" }
	end
	-- A request can still arrive while its sender is leaving.
	if player.Parent ~= Players then
		return { ok = false, error = "PlayerLeft" }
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
	VehicleAppearance.applyPaint(model, definition.defaultPaint)
	VehicleAppearance.recordPaint(model, definition.defaultPaint)
	model:PivotTo(bay.CFrame * CFrame.new(0, bay.Size.Y / 2, 0))

	-- The owner always has their whole car loaded; for others it streams as one unit.
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:AddPersistentPlayer(player)

	active[player] = { model = model, bay = bay }
	model.Parent = vehiclesFolder
	return { ok = true, value = true }
end

function VehicleService.setPaint(player: Player, value: unknown): Types.RemoteResult<Types.Paint>
	local vehicle = active[player]
	if not vehicle then
		return { ok = false, error = "NoVehicle" }
	end

	local result = PaintRules.parse(value)
	if result.ok then
		VehicleAppearance.applyPaint(vehicle.model, result.value)
		VehicleAppearance.recordPaint(vehicle.model, result.value)
	end
	return result
end

function VehicleService.start()
	loadBaseModels()
	loadBays()

	RemoteRegistry.bind("SpawnVehicle", VehicleService.spawn)
	RemoteRegistry.bind("SetPaint", VehicleService.setPaint)
	Players.PlayerRemoving:Connect(VehicleService.despawn)
end

return VehicleService
