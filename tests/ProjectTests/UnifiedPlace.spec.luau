--[[
	Checks the world of the built place: the lobby, the track and the way between them. The same
	checks run in scripts/build-place.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local PlaceCheck = require("../../scripts/place/PlaceCheck")
local TestKit = require("../TestKit")

local PLACE_PATH = "build/AutomotiveShowdown.rbxl"

local function problemsAfter(mutate: (workspace: any) -> ()): { string }
	local place: any = roblox.deserializePlace(fs.readFile(PLACE_PATH))
	mutate(place:FindFirstChild("Workspace"))
	return PlaceCheck.check(place)
end

return {
	{
		name = "the place is complete, and every car can stand on every bay and drive out",
		run = function()
			TestKit.equal(table.concat(problemsAfter(function() end), "\n"), "")
		end,
	},
	{
		name = "a moved garage, a blocked bay and a missing lift are reported",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(workspace)
					workspace.Garage.WorldPivotData *= roblox.CFrame.new(1, 0, 0)
				end),
				"not at GarageLink"
			)
			TestKit.hasMessage(
				problemsAfter(function(workspace)
					local crate: any = roblox.Instance.new("Part")
					crate.Name = "Crate"
					crate.Anchored = true
					crate.Size = roblox.Vector3.new(4, 4, 4)
					crate.CFrame = workspace.Garage.Bays:GetChildren()[1].CFrame
						* roblox.CFrame.new(0, 2, 0)
					crate.Parent = workspace.Garage
				end),
				"Crate"
			)
			TestKit.hasMessage(
				problemsAfter(function(workspace)
					workspace.Garage:FindFirstChild("PRP_Lobby_ScissorLift_02", true):Destroy()
				end),
				"has nothing to stand on"
			)
		end,
	},
	{
		name = "wheels can find everything they can touch",
		run = function()
			local place: any = roblox.deserializePlace(fs.readFile(PLACE_PATH))
			for _, part in place:FindFirstChild("Workspace").Garage:GetDescendants() do
				if part:IsA("BasePart") and part.CanCollide then
					TestKit.isTrue(part.CanQuery, `{part:GetFullName()} can be found by raycasts`)
					TestKit.isTrue(part.Anchored, `{part:GetFullName()} is anchored`)
				end
			end
		end,
	},
}
