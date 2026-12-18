local roblox = require("@lune/roblox")

local GarageMeshIds = require("../../scripts/models/GarageMeshIds")
local TestKit = require("../TestKit")

local Instance, Vector3 = roblox.Instance, roblox.Vector3

-- 4 wide, 2 deep and 6 high, in Blender's axes.
local ASSETS = { Rack = { low = { -2, -1, 0 }, high = { 2, 1, 6 }, shape = "abc" } }

-- An imported mesh, inside a model as Studio does it.
local function imported(size: any, id: string): any
	local folder: any = Instance.new("Folder")
	local model: any = Instance.new("Model")
	model.Name = "Rack"
	model.Parent = folder
	local part: any = Instance.new("MeshPart")
	part.Name = "Rack_mesh"
	part.Size = size
	part.MeshId = id
	part.Parent = model
	return folder
end

local function firstProblem(root: any): string
	return GarageMeshIds.collect(root, ASSETS :: any).problems[1] or "none"
end

local function says(text: string, expected: string)
	TestKit.isTrue(string.find(text, expected, 1, true) ~= nil, `"{text}" says "{expected}"`)
end

return {
	{
		name = "an imported mesh is recorded with the version that was uploaded",
		run = function()
			local root = imported(Vector3.new(4, 6, 2), "rbxassetid://12")
			local result = GarageMeshIds.collect(root, ASSETS :: any)
			TestKit.equal(#result.problems, 0, "problems")
			TestKit.equal(result.ids.Rack.id, "rbxassetid://12", "id")
			TestKit.equal(result.ids.Rack.shape, "abc", "shape")
		end,
	},
	{
		name = "a wrong size, a missing upload, a repeat and an absent mesh are refused",
		run = function()
			says(firstProblem(imported(Vector3.new(0.04, 0.06, 0.02), "rbxassetid://1")), "Scale")
			says(firstProblem(imported(Vector3.new(4, 6, 2), "")), "no uploaded id")
			says(firstProblem(Instance.new("Folder")), "was not found")
			local twice = imported(Vector3.new(4, 6, 2), "rbxassetid://1")
			imported(Vector3.new(4, 6, 2), "rbxassetid://2"):GetChildren()[1].Parent = twice
			says(firstProblem(twice), "more than once")
		end,
	},
	{
		name = "a mesh already uploaded in its current shape keeps its id and need not be imported again",
		run = function()
			local assets = {
				Rack = ASSETS.Rack,
				Bench = { low = { -1, -1, 0 }, high = { 1, 1, 2 }, shape = "new" },
			}
			local uploaded = { Bench = { id = "rbxassetid://7", shape = "new" } }
			local result = GarageMeshIds.collect(
				imported(Vector3.new(4, 6, 2), "rbxassetid://12"),
				assets :: any,
				uploaded
			)
			TestKit.equal(#result.problems, 0, "problems")
			TestKit.equal(result.ids.Bench.id, "rbxassetid://7", "kept id")
			TestKit.equal(result.ids.Rack.id, "rbxassetid://12", "new id")
			local changed = { Rack = { id = "rbxassetid://3", shape = "old" } }
			says(
				GarageMeshIds.collect(Instance.new("Folder"), ASSETS :: any, changed).problems[1],
				"was not found"
			)
		end,
	},
}
