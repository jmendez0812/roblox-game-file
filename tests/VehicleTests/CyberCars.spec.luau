--[[
	The cyber cars (art/cars): their catalogue entries match their rigs and their export, and the
	export assembles into models that meet the contract.
]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local ModelAssembler = require("../../scripts/models/ModelAssembler")
local TestKit = require("../TestKit")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")
local VehicleRigs = require("../../scripts/models/VehicleRigs")

local MANIFEST = "art/export/cars_manifest.json"
local CARS = { "hypercar_01", "muscle_coupe_01" }

local function cars(): { [string]: any }
	local result = {}
	for _, id in CARS do
		result[id] = assert(VehicleConfig[id], `{id} is not in VehicleConfig`)
	end
	return result
end

local function near(actual: number, expected: number, tolerance: number, context: string)
	TestKit.isTrue(
		math.abs(actual - expected) <= tolerance,
		`{context}: expected {expected}, got {actual}`
	)
end

return {
	{
		name = "each cyber car has a rig whose wheels match its wheelbase and wheel size",
		run = function()
			for id, vehicle in cars() do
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
			for id, vehicle in cars() do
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
			for id in cars() do
				assert(result.models[`Vehicles/{id}.rbxm`], `{id} was not built as a vehicle`)
			end
		end,
	},
}
