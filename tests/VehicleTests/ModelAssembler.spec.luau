--[[
	Assembles models from a made-up Blender export and checks the mistakes that would
	otherwise only show up as a broken car in Studio.
]]

local roblox = require("@lune/roblox")

local ModelAssembler = require("../../scripts/models/ModelAssembler")
local TestKit = require("../TestKit")
local VehicleRigs = require("../../scripts/models/VehicleRigs")

local function entry(assetId: string, material: string, center: { number }): any
	return {
		mesh = `{assetId}__{material}`,
		material = material,
		center = center,
		size = { 2, 1, 4 },
		triangles = 12,
	}
end

local function manifest(): any
	return {
		tuner_coupe_01 = {
			pivot = { 0, 0, 0 },
			meshes = {
				entry("tuner_coupe_01", "Paint", { 0, 2, 0.5 }),
				entry("tuner_coupe_01", "Glass", { 0, 3.5, 1 }),
			},
		},
		hood_hoshi_stock = {
			pivot = { 0, 2.95, -4.7 },
			meshes = { entry("hood_hoshi_stock", "Paint", { 0, 2.9, -4.5 }) },
		},
		wheels_apex_five = {
			pivot = { 0, 0, 0 },
			meshes = { entry("wheels_apex_five", "Alloy", { 0.1, 0, 0 }) },
		},
	}
end

local function idsFor(export: any): { [string]: string }
	local ids: { [string]: string } = {}
	for _, asset in export do
		for _, mesh in asset.meshes do
			ids[mesh.mesh] = "rbxassetid://123"
		end
	end
	return ids
end

-- Saves and loads the model, because some properties do not survive that.
local function reloaded(model: any): any
	return roblox.deserializeModel(roblox.serializeModel({ model }))[1]
end

local function problemsAfter(mutate: (export: any, ids: any) -> ()): { string }
	local export = manifest()
	local ids = idsFor(export)
	mutate(export, ids)
	return ModelAssembler.assemble(export, ids).problems
end

return {
	{
		name = "builds vehicles and parts that keep their meshes when saved",
		run = function()
			local export = manifest()
			local result = ModelAssembler.assemble(export, idsFor(export))
			TestKit.equal(table.concat(result.problems, "; "), "")

			local car = reloaded(result.models["Vehicles/tuner_coupe_01.rbxm"])
			TestKit.equal(car.PrimaryPart, car.Root, "PrimaryPart")
			local paint = car.Body.Paint
			TestKit.equal(paint.ClassName, "MeshPart")
			TestKit.equal(paint.MeshId, "rbxassetid://123")
			TestKit.equal(paint.Size, roblox.Vector3.new(2, 1, 4), "Size")
			TestKit.equal((paint :: any).InitialSize, paint.Size, "InitialSize")
			TestKit.equal(paint.CFrame.Position, roblox.Vector3.new(0, 2, 0.5), "position")
			TestKit.isTrue(paint.CFrame.LookVector.Z > 0.999, "undoes the importer's half turn")
			TestKit.isTrue(paint:HasTag("Paintable"), "paint takes the body color")
			TestKit.isTrue(not car.Body.Glass:HasTag("Paintable"), "glass does not")

			local hood = reloaded(result.models["Parts/hood_hoshi_stock.rbxm"])
			TestKit.equal(hood.PrimaryPart, nil, "part PrimaryPart")
			TestKit.equal(
				hood.WorldPivotData.Position,
				car.Root.CFrame.Position + car.Root.Hood.CFrame.Position,
				"hood pivot"
			)
		end,
	},
	{
		name = "lists every mesh without a usable id, and builds nothing",
		run = function()
			local result = ModelAssembler.assemble(manifest(), { wheels_apex_five__Alloy = "123" })
			TestKit.hasMessage(result.problems, "tuner_coupe_01__Paint: no asset id")
			TestKit.hasMessage(result.problems, "tuner_coupe_01__Glass: no asset id")
			TestKit.hasMessage(result.problems, "hood_hoshi_stock__Paint: no asset id")
			TestKit.hasMessage(result.problems, 'wheels_apex_five__Alloy: "123" is not like')
			TestKit.equal(next(result.models), nil, "models")
		end,
	},
	{
		name = "reports unknown materials and misplaced pivots",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(export)
					export.wheels_apex_five.meshes[1].material = "Gold"
				end),
				'unknown material "Gold"'
			)
			TestKit.hasMessage(
				problemsAfter(function(export)
					export.hood_hoshi_stock.pivot = { 0, 2.95, -4 }
				end),
				"hood_hoshi_stock: pivot"
			)
		end,
	},
	{
		name = "reports a vehicle with nothing to paint, or with no rig",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(export)
					table.remove(export.tuner_coupe_01.meshes, 1)
				end),
				"tuner_coupe_01: no part has the Paintable tag"
			)
			local rig = VehicleRigs.rigs.sports_coupe_01
			VehicleRigs.rigs.sports_coupe_01 = nil :: any
			local problems = problemsAfter(function(export)
				export.sports_coupe_01 = export.tuner_coupe_01
			end)
			VehicleRigs.rigs.sports_coupe_01 = rig
			TestKit.hasMessage(problems, "sports_coupe_01: has no entry")
		end,
	},
	{
		name = "adds baked PBR maps once every id is recorded, and keeps paint paintable",
		run = function()
			local export = manifest()
			local paint = export.tuner_coupe_01.meshes[1]
			paint.surface = "Car_Body"
			paint.colorMap = false
			local glass = export.tuner_coupe_01.meshes[2]
			glass.surface = "Car_Detail"
			local textures = {
				Car_Body_NormalMap = "rbxassetid://11",
				Car_Body_RoughnessMap = "rbxassetid://12",
				Car_Body_MetalnessMap = "rbxassetid://13",
				Car_Detail_ColorMap = "rbxassetid://20",
				Car_Detail_NormalMap = "",
			}
			local result = ModelAssembler.assemble(export, idsFor(export), textures)
			TestKit.equal(table.concat(result.problems, "; "), "")
			local car = reloaded(result.models["Vehicles/tuner_coupe_01.rbxm"])
			local appearance = car.Body.Paint:FindFirstChildOfClass("SurfaceAppearance")
			TestKit.isTrue(appearance ~= nil, "painted mesh has a SurfaceAppearance")
			TestKit.equal(appearance.NormalMap, "rbxassetid://11")
			TestKit.equal(appearance.ColorMap, "", "no ColorMap, so the paint color shows")
			TestKit.isTrue(car.Body.Paint:HasTag("Paintable"), "still paintable")
			TestKit.equal(car.Body.Glass:FindFirstChildOfClass("SurfaceAppearance"), nil)
			TestKit.equal(table.concat(result.untextured, ","), "tuner_coupe_01__Glass")
		end,
	},
}
