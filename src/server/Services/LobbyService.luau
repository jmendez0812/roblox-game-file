--[[
	The showroom: where players arrive, the featured car on its platform, and travel between the
	showroom and the garage.

	Players spawn in Workspace.Showroom. The garage keeps its spawn point only as a place to travel
	to, so its existing tests and tools still find it. The showroom is built by
	scripts/blockouts/Showroom.luau; this service only adds what needs the server, such as the car.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local BuildRules = require(Shared.Vehicles.BuildRules)
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.GameConfig)
local ModelContract = require(Shared.Vehicles.ModelContract)
local Types = require(Shared.Types)
local VehicleAppearance = require(Shared.Vehicles.VehicleAppearance)
local VehicleConfig = require(Shared.Config.VehicleConfig)
local RemoteRegistry = require("../Network/RemoteRegistry")

-- Arriving players stand on a ring this far from the spawn's centre, so they do not stack.
local ARRIVAL_SPREAD = 3
-- How high above the spawn surface a character's pivot goes.
local ARRIVAL_HEIGHT = 3.5
local FEATURED_CAR_NAME = "FeaturedCar"

local Lift = require("./LiftService")
local PartsCargo = require("./PartsCargo")
local LobbyService = {}

local function destinations(): { [string]: BasePart? }
	local showroom = Workspace:FindFirstChild(Constants.SHOWROOM_NAME)
	local garage = Workspace:FindFirstChild("Garage")
	local function spawnOf(place: Instance?): BasePart?
		local spawn = place and place:FindFirstChild("Spawn")
		return if spawn and spawn:IsA("BasePart") then spawn else nil
	end
	return { Showroom = spawnOf(showroom), Garage = spawnOf(garage) }
end

-- Puts a display-only copy of the featured car on the platform: anchored, no seat, nothing to
-- drive, and nothing for the camera, clicks or feet to hit. Clients turn it.
local function placeFeaturedCar(showroom: Instance)
	local mount = showroom:FindFirstChild("CarMount", true)
	local definition = VehicleConfig[GameConfig.lobby.featuredVehicleId]
	local folder = ServerStorage.Assets:FindFirstChild("Vehicles")
	local base = folder and folder:FindFirstChild(definition.baseModelName)
	if not mount or not mount:IsA("BasePart") or not base or not base:IsA("Model") then
		warn("[LobbyService] The featured car or its platform is missing; the platform stays empty")
		return
	end
	local problems = ModelContract.check(base, definition)
	if #problems > 0 then
		warn(`[LobbyService] The featured car is not shown:\n- {table.concat(problems, "\n- ")}`)
		return
	end

	local model = base:Clone()
	model.Name = FEATURED_CAR_NAME
	model:SetAttribute("DisplayVehicleId", definition.id)
	local preview = BuildRules.default(definition)
	preview.paint = { colorHex = "#E45B22", finish = "Metallic" }
	VehicleAppearance.apply(model, preview)
	for _, item in model:GetDescendants() do
		if item:IsA("Seat") or item:IsA("VehicleSeat") or item:IsA("ProximityPrompt") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		end
	end
	model:PivotTo(mount.CFrame * CFrame.new(0, mount.Size.Y / 2, 0))
	model.Parent = mount.Parent
end

function LobbyService.travel(
	player: Player,
	destination: unknown,
	internal: boolean?
): Types.RemoteResult<boolean>
	if not internal and player:GetAttribute("MatchId") then
		return { ok = false, error = "InMatch" }
	end
	if destination ~= "Showroom" and destination ~= "Garage" then
		return { ok = false, error = "InvalidDestination" }
	end
	local spawn = destinations()[destination]
	if not spawn then
		return { ok = false, error = "Unavailable" }
	end

	local function getHumanoid(): Humanoid?
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return if humanoid and humanoid.Health > 0 then humanoid else nil
	end
	local humanoid = getHumanoid()
	if not humanoid then
		return { ok = false, error = "NoCharacter" }
	end
	if humanoid.SeatPart then
		return { ok = false, error = "InVehicle" }
	end

	local angle = math.random() * math.pi * 2
	local arrival = spawn.CFrame
		* CFrame.new(
			math.cos(angle) * ARRIVAL_SPREAD,
			spawn.Size.Y / 2 + ARRIVAL_HEIGHT,
			math.sin(angle) * ARRIVAL_SPREAD
		)
	-- Loads the destination around the player first, so they never land on missing ground.
	pcall(player.RequestStreamAroundAsync, player, arrival.Position)

	if not internal and player:GetAttribute("MatchId") then
		return { ok = false, error = "InMatch" }
	end
	-- The request yielded: check again that nothing changed.
	humanoid = getHumanoid()
	if not humanoid or player.Parent ~= Players then
		return { ok = false, error = "NoCharacter" }
	end
	if humanoid.SeatPart then
		return { ok = false, error = "InVehicle" }
	end
	Lift.reset(player)
	PartsCargo.clear(player)
	local character = player.Character :: Model
	character:SetAttribute("HoldingTablet", nil)
	character:PivotTo(arrival)
	return { ok = true, value = true }
end

function LobbyService.start()
	local showroom = Workspace:FindFirstChild(Constants.SHOWROOM_NAME)
	if showroom then
		-- Players arrive in the showroom. The garage's spawn stays as a travel destination.
		local garage = Workspace:FindFirstChild("Garage")
		local garageSpawn = garage and garage:FindFirstChild("Spawn")
		if garageSpawn and garageSpawn:IsA("SpawnLocation") then
			garageSpawn.Enabled = false
		end
		placeFeaturedCar(showroom)
	else
		warn("[LobbyService] There is no showroom; players arrive in the garage")
	end
	RemoteRegistry.bind("Travel", function(player, destination)
		return LobbyService.travel(player, destination)
	end)
end

return LobbyService
