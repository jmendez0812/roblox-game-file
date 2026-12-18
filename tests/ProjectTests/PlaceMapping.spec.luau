--[[
	Opens the place file built by Rojo and checks that code landed in the right
	services. Build first: scripts/check.luau does this automatically.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local GameConfig = require("../../src/shared/Config/GameConfig")
local ModelContract = require("../../src/shared/Vehicles/ModelContract")
local PartConfig = require("../../src/shared/Config/PartConfig")
local TestKit = require("../TestKit")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")

local PLACE_PATH = "build/AutomotiveShowdown.rbxl"

local function find(path: string): any
	local instance: any = roblox.deserializePlace(fs.readFile(PLACE_PATH))
	for _, name in string.split(path, ".") do
		instance = instance:FindFirstChild(name)
		if not instance then
			error(`{path} is missing from the built place (stopped at {name})`, 2)
		end
	end
	return instance
end

return {
	{
		name = "scripts map to the correct services and classes",
		run = function()
			local expected = {
				["ServerScriptService.Server.ServerBootstrap"] = "Script",
				["ServerScriptService.Server.Network.RemoteRegistry"] = "ModuleScript",
				["StarterPlayer.StarterPlayerScripts.Client.ClientBootstrap"] = "LocalScript",
				["StarterPlayer.StarterPlayerScripts.Client.Network.RemoteClient"] = "ModuleScript",
				["ReplicatedStorage.Shared.Types"] = "ModuleScript",
				["ReplicatedStorage.Shared.Config.VehicleConfig"] = "ModuleScript",
				["ReplicatedStorage.Shared.Network.RemoteDefinitions"] = "ModuleScript",
				["ServerScriptService.Server.DevTools.DevUserIds"] = "ModuleScript",
				["StarterPlayer.StarterPlayerScripts.Client.DevTools.ToolkitController"] = "ModuleScript",
				["ServerStorage.Assets"] = "Folder",
			}
			for path, className in expected do
				TestKit.equal(find(path).ClassName, className, path)
			end
		end,
	},
	{
		name = "the Studio tests are not part of the game",
		run = function()
			for _, service in { "ServerScriptService", "StarterPlayer", "ReplicatedStorage" } do
				for _, descendant in find(service):GetDescendants() do
					TestKit.isTrue(
						not string.find(descendant.Name, "StudioTest", 1, true),
						`{descendant:GetFullName()} is not a Studio test`
					)
				end
			end
			local workspace = find("Workspace")
			TestKit.equal(workspace:GetAttribute("StudioTest"), nil, "the test request")
		end,
	},
	{
		name = "no server code is replicated to clients",
		run = function()
			for _, service in { "ReplicatedStorage", "StarterPlayer" } do
				for _, descendant in find(service):GetDescendants() do
					TestKit.isTrue(
						descendant.ClassName ~= "Script",
						`{descendant:GetFullName()} is not a server Script`
					)
				end
			end
		end,
	},
	{
		name = "the garage has a floor, a spawn point and a bay for every player",
		run = function()
			TestKit.equal(
				find("Workspace.Garage.S1_Floors.FLR_Lobby").Anchored,
				true,
				"floor anchored"
			)
			TestKit.equal(find("Workspace.Garage.Spawn").ClassName, "SpawnLocation")
			local bayCount = #find("Workspace.Garage.Bays"):GetChildren()
			TestKit.isTrue(bayCount >= GameConfig.match.maxPlayers, `{bayCount} bays is enough`)
		end,
	},
	{
		name = "the showroom is where players arrive, apart from the garage and the track",
		run = function()
			local showroom = find("Workspace.Showroom")
			TestKit.equal(showroom.ModelStreamingMode.Name, "Persistent", "always loaded")
			local spawn = find("Workspace.Showroom.Spawn")
			TestKit.equal(spawn.ClassName, "SpawnLocation")
			TestKit.equal(spawn.Enabled, true, "spawn enabled")

			local bounds = find("Workspace.Showroom.Bounds")
			local function inside(position: any): boolean
				local point = bounds.CFrame:PointToObjectSpace(position)
				local half = bounds.Size / 2
				return math.abs(point.X) <= half.X
					and math.abs(point.Y) <= half.Y
					and math.abs(point.Z) <= half.Z
			end
			-- The client reads "in the showroom" from these bounds.
			TestKit.isTrue(
				inside(spawn.CFrame.Position + roblox.Vector3.new(0, 3, 0)),
				"spawn is inside the bounds"
			)
			TestKit.isTrue(
				inside(find("Workspace.Showroom.MenuCamera").CFrame.Position),
				"menu camera inside"
			)
			TestKit.isTrue(
				inside(find("Workspace.Showroom.Display.CarMount").CFrame.Position),
				"car mount inside"
			)
			TestKit.isTrue(
				not inside(find("Workspace.Garage.Spawn").CFrame.Position),
				"garage spawn is outside"
			)
			for _, part in find("Workspace.TestTrack"):GetDescendants() do
				if part:IsA("BasePart") then
					TestKit.isTrue(
						not inside(part.CFrame.Position),
						`{part:GetFullName()} is outside the showroom`
					)
				end
			end

			local actions: { [string]: number } = {}
			local terminals = 0
			for _, item in showroom:GetDescendants() do
				if item:IsA("ProximityPrompt") then
					local action = item:GetAttribute("LobbyAction")
					actions[action] = (actions[action] or 0) + 1
				end
				if item:HasTag("ShowdownTerminal") then
					terminals += 1
				end
			end
			TestKit.isTrue((actions.Matchmaking or 0) >= 1, "a matchmaking terminal prompt")
			TestKit.isTrue((actions.Garage or 0) >= 1, "a garage entrance prompt")
			TestKit.isTrue(terminals >= 1, "the server can find a terminal to measure reach from")
		end,
	},
	{
		name = "the test track has ground at the garage's level and a place to reset cars to",
		run = function()
			local track = find("Workspace.TestTrack")
			local ground = track.Ground:FindFirstChild("Ground")
			local garageFloor = find("Workspace.Garage.S1_Floors.FLR_Lobby")
			local function top(part: any): number
				return part.CFrame.Position.Y + part.Size.Y / 2
			end
			TestKit.equal(top(ground), top(garageFloor), "ground level")
			local points = track.ResetPoints:GetChildren()
			TestKit.isTrue(#points >= 6, `{#points} reset points`)
			for index, point in points do
				TestKit.equal(point.CFrame.Position.Y, top(ground), "reset height")
				for other = index + 1, #points do
					local gap = (points[other].CFrame.Position - point.CFrame.Position).Magnitude
					TestKit.isTrue(gap >= 12, "reset points leave room for a car each")
				end
			end
			for _, part in track:GetDescendants() do
				if part:IsA("BasePart") then
					local isLoose = part:FindFirstAncestor("Cones") ~= nil
					TestKit.equal(part.Anchored, not isLoose, `{part:GetFullName()} anchored`)
				end
			end
		end,
	},
	{
		name = "every starter vehicle has a model, so new players can get a car",
		run = function()
			local models = find("ServerStorage.Assets.Vehicles")
			for id, vehicle in VehicleConfig do
				if vehicle.unlock.kind == "Starter" then
					TestKit.isTrue(models:FindFirstChild(vehicle.baseModelName) ~= nil, id)
				end
			end
		end,
	},
	{
		name = "every part in the catalogue has a usable model",
		run = function()
			local models = find("ReplicatedStorage.PartModels")
			for id in PartConfig do
				local model = models:FindFirstChild(id)
				assert(model, `{id} has no model in assets/Parts`)
				TestKit.equal(table.concat(ModelContract.checkPart(model), "; "), "", id)
			end
		end,
	},
	{
		name = "streaming is enabled",
		run = function()
			TestKit.equal(find("Workspace").StreamingEnabled, true)
		end,
	},
}
