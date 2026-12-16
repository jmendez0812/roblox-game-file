--[[
	The cyber cars wait in scripts/models/CyberCars until their meshes are uploaded. These tests
	prove now that their entries are valid in the real catalogue and match their rigs and export.
]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local ConfigValidator = require("../../src/shared/Config/ConfigValidator")
local CyberCars = require("../../scripts/models/CyberCars")
local ModelAssembler = require("../../scripts/models/ModelAssembler")
local DrivingConfig = require("../../src/shared/Config/DrivingConfig")
local GameConfig = require("../../src/shared/Config/GameConfig")
local HandlingConfig = require("../../src/shared/Config/HandlingConfig")
local PartConfig = require("../../src/shared/Config/PartConfig")
local PlaytestConfig = require("../../src/shared/Config/PlaytestConfig")
local SlotConfig = require("../../src/shared/Config/SlotConfig")
local SuspensionConfig = require("../../src/shared/Config/SuspensionConfig")
local TestKit = require("../TestKit")
local ThemeConfig = require("../../src/shared/Config/ThemeConfig")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")
local VehicleRigs = require("../../scripts/models/VehicleRigs")

local MANIFEST = "art/export/cars_manifest.json"

local function near(actual: number, expected: number, tolerance: number, context: string)
	TestKit.isTrue(
		math.abs(actual - expected) <= tolerance,
		`{context}: expected {expected}, got {actual}`
	)
end

local function merged(live: any, extra: any): any
	local result = table.clone(live)
	for key, value in extra do
		assert(result[key] == nil, `{key} is already in the live catalogue`)
		result[key] = value
	end
	return result
end

return {
	{
		name = "the cyber cars pass ConfigValidator when added to the real catalogue",
		run = function()
			local problems = ConfigValidator.validate(
				GameConfig,
				merged(VehicleConfig, CyberCars.vehicles),
				ThemeConfig,
				merged(PartConfig, CyberCars.parts),
				SlotConfig,
				SuspensionConfig,
				merged(HandlingConfig, CyberCars.handling),
				DrivingConfig,
				PlaytestConfig
			)
			TestKit.equal(table.concat(problems, "\n"), "")
		end,
	},
	{
		name = "each cyber car has a rig whose wheels match its wheelbase and wheel size",
		run = function()
			for id, vehicle in CyberCars.vehicles do
				local rig = VehicleRigs.rigs[id]
				assert(rig, `{id} has no rig`)
				local front = rig.attachments.FrontLeftWheel
				local rear = rig.attachments.RearLeftWheel
				near(rear[3] - front[3], vehicle.dimensions.wheelbase, 0.05, `{id} wheelbase`)
				near(front[2], vehicle.dimensions.wheelDiameter / 2, 0.01, `{id} axle height`)
				for _, slot in vehicle.slots do
					if slot ~= "Wheels" then
						assert(rig.attachments[slot], `{id} has no {slot} attachment`)
					end
				end
			end
		end,
	},
	{
		name = "the export names every cyber asset, under the triangle limit, with known pivots",
		run = function()
			if not fs.isFile(MANIFEST) then
				return
			end
			local manifest = serde.decode("json", fs.readFile(MANIFEST))
			for id, vehicle in CyberCars.vehicles do
				assert(manifest[id], `{id} is not in {MANIFEST}`)
				for slot, partId in vehicle.stockParts do
					local asset = manifest[partId]
					assert(asset, `{partId} is not in {MANIFEST}`)
					if slot ~= "Wheels" then
						local mount = VehicleRigs.rigs[id].attachments[slot]
						for axis = 1, 3 do
							near(asset.pivot[axis], mount[axis], 0.001, `{partId} pivot`)
						end
					end
				end
			end
			for id, asset in manifest do
				for _, mesh in asset.meshes do
					assert(mesh.triangles <= 10000, `{mesh.mesh} has {mesh.triangles} triangles`)
				end
				assert(#asset.meshes > 0, `{id} has no meshes`)
			end
		end,
	},
	{
		name = "the cyber cars assemble into models that meet the contract",
		run = function()
			if not fs.isFile(MANIFEST) then
				return
			end
			local manifest = serde.decode("json", fs.readFile(MANIFEST))
			local ids = {}
			for _, asset in manifest do
				for _, mesh in asset.meshes do
					ids[mesh.mesh] = "rbxassetid://1"
				end
			end
			local result = ModelAssembler.assemble(manifest, ids, {})
			TestKit.equal(table.concat(result.problems, "\n"), "")
			TestKit.equal(table.concat(result.unused, ","), "")
			for id in CyberCars.vehicles do
				assert(result.models[`Vehicles/{id}.rbxm`], `{id} was not built as a vehicle`)
			end
		end,
	},
}
