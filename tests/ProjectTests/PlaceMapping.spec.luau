--[[
	Opens the place file built by Rojo and checks that code landed in the right
	services. Build first: scripts/check.luau does this automatically.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local TestKit = require("../TestKit")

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
				["ServerStorage.Assets"] = "Folder",
			}
			for path, className in expected do
				TestKit.equal(find(path).ClassName, className, path)
			end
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
		name = "players have a floor and a spawn point",
		run = function()
			TestKit.equal(find("Workspace.Foundation.Floor").Anchored, true, "floor anchored")
			TestKit.equal(find("Workspace.Foundation.Spawn").ClassName, "SpawnLocation")
		end,
	},
	{
		name = "streaming is enabled",
		run = function()
			TestKit.equal(find("Workspace").StreamingEnabled, true)
		end,
	},
}
