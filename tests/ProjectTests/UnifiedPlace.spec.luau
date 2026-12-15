--[[
	Checks the world of the built place: the lobby, the track and the way between them. The same
	checks run in scripts/build-place.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local DrivingConfig = require("../../src/shared/Config/DrivingConfig")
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
		name = "every prop that cars drive onto has a low deck",
		run = function()
			local place: any = roblox.deserializePlace(fs.readFile(PLACE_PATH))
			local decks: { [string]: number } = {}
			for _, item in place:FindFirstChild("Workspace").Garage:GetDescendants() do
				local prop = item:GetAttribute("Prop")
				if not item:IsA("Model") or not prop then
					continue
				end
				local highest = item.WorldPivotData.Position.Y + DrivingConfig.driveOnHeight
				for _, part in item:GetDescendants() do
					if
						part:IsA("BasePart")
						and part.CanCollide
						and part.CFrame.Position.Y + part.Size.Y / 2 <= highest
					then
						decks[prop] = (decks[prop] or 0) + 1
					end
				end
			end
			for _, prop in DrivingConfig.driveOnProps do
				TestKit.isTrue((decks[prop] or 0) > 0, `{prop} has a deck to drive on`)
			end
		end,
	},
	{
		name = "sign text is scaled to its board",
		run = function()
			local place: any = roblox.deserializePlace(fs.readFile(PLACE_PATH))
			local count = 0
			for _, item in place:FindFirstChild("Workspace").Garage:GetDescendants() do
				if item:IsA("TextLabel") then
					count += 1
					-- Roblox ignores TextScaled when wrapping is off.
					TestKit.isTrue(item.TextScaled and item.TextWrapped, `{item.Text} is scaled`)
				end
			end
			TestKit.isTrue(count > 50, `found {count} sign texts`)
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
