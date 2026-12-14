--[[
	Prints the vehicle catalogue and rigs as JSON, for tools/asset_pipeline.

	Usage: lune run scripts/describe-vehicles
	This keeps VehicleConfig the only place that states a car's size, slots and name.
]]

local serde = require("@lune/serde")

local VehicleConfig = require("../src/shared/Config/VehicleConfig")
local VehicleRigs = require("./models/VehicleRigs")

local output: { [string]: any } = {}
for id, vehicle in VehicleConfig do
	local rig = VehicleRigs.rigs[id]
	output[id] = {
		displayName = vehicle.displayName,
		category = vehicle.category,
		dimensions = vehicle.dimensions,
		slots = vehicle.slots,
		attachments = if rig then rig.attachments else nil,
	}
end
print(serde.encode("json", output))
