local BuildRules = require("../../src/shared/Vehicles/BuildRules")
local PartConfig = require("../../src/shared/Config/PartConfig")
local PartRules = require("../../src/shared/Vehicles/PartRules")
local TestKit = require("../TestKit")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")

local hoshi = VehicleConfig.tuner_coupe_01
local PAINT = { colorHex = "#FFFFFF", finish = "Gloss" }

local function expectRejected(value: any, expectedError: string)
	local result = BuildRules.parse(value, hoshi)
	assert(not result.ok, `expected {expectedError}, but the build was accepted`)
	TestKit.equal(result.error, expectedError)
end

return {
	{
		name = "accepts a valid build and fills unmentioned slots with factory parts",
		run = function()
			local result = BuildRules.parse(
				{ paint = PAINT, suspension = "Stock", parts = { Wheels = "wheels_apex_five" } },
				hoshi
			)
			assert(result.ok, "expected the build to be accepted")
			TestKit.equal(result.value.parts.Wheels, "wheels_apex_five")
			TestKit.equal(result.value.parts.Spoiler, hoshi.stockParts.Spoiler)
		end,
	},
	{
		name = "ignores a vehicle id and extra fields sent by the client",
		run = function()
			local result = BuildRules.parse({
				paint = PAINT,
				suspension = "Stock",
				parts = {},
				vehicleId = "sports_coupe_01",
				cost = -5,
			}, hoshi)
			assert(result.ok, "expected the build to be accepted")
			TestKit.equal(result.value.vehicleId, hoshi.id)
			TestKit.equal((result.value :: any).cost, nil, "extra field")
		end,
	},
	{
		name = "rejects values that are not builds",
		run = function()
			for _, value in { 5, "build", true } :: { any } do
				expectRejected(value, "InvalidBuild")
			end
			expectRejected(nil, "InvalidBuild")
			expectRejected({ parts = {} }, "InvalidPaint")
			expectRejected({ paint = PAINT, suspension = "Stock" }, "InvalidParts")
			expectRejected(
				{ paint = PAINT, suspension = "Stock", parts = "Wheels" },
				"InvalidParts"
			)
		end,
	},
	{
		name = "accepts only the suspension presets the vehicle offers",
		run = function()
			for _, preset in hoshi.suspensionPresets do
				local result =
					BuildRules.parse({ paint = PAINT, parts = {}, suspension = preset }, hoshi)
				assert(result.ok, `expected {preset} to be accepted`)
				TestKit.equal(result.value.suspension, preset)
			end
			expectRejected({ paint = PAINT, parts = {} }, "InvalidSuspension")
			for _, preset in { "Lifted", "stock", "", 1, true, {} } :: { any } do
				expectRejected(
					{ paint = PAINT, parts = {}, suspension = preset },
					"InvalidSuspension"
				)
			end
		end,
	},
	{
		name = "rejects slots that do not exist or cannot be customized yet",
		run = function()
			for _, slot in { "Wings", "Accessories", "Exhaust", 1 } :: { any } do
				expectRejected(
					{ paint = PAINT, suspension = "Stock", parts = { [slot] = "wheels_apex_five" } },
					"InvalidSlot"
				)
			end
		end,
	},
	{
		name = "rejects unknown parts and parts placed in the wrong slot",
		run = function()
			for _, partId in { "wheels_nope", "spoiler_gt_wing", "", 7, {} } :: { any } do
				expectRejected(
					{ paint = PAINT, suspension = "Stock", parts = { Wheels = partId } },
					"InvalidPart"
				)
			end
		end,
	},
	{
		name = "rejects a part that does not fit the vehicle",
		run = function()
			local pickup = TestKit.deepCopy(VehicleConfig.offroad_pickup_01)
			pickup.stockParts = { Wheels = "wheels_hoshi_stock" }
			local result = BuildRules.parse(
				{ paint = PAINT, suspension = "Stock", parts = { Wheels = "wheels_apex_five" } },
				pickup
			)
			assert(not result.ok, "road wheels must not fit the pickup")
			TestKit.equal(result.error, "PartDoesNotFit")
		end,
	},
	{
		name = "changing a build never changes the catalogue",
		run = function()
			local build = BuildRules.default(hoshi)
			build.parts.Wheels = "changed"
			build.paint.colorHex = "#000000"
			TestKit.equal(hoshi.stockParts.Wheels, "wheels_hoshi_stock")
			TestKit.isTrue(hoshi.defaultPaint.colorHex ~= "#000000", "default paint unchanged")
		end,
	},
	{
		name = "same compares paint, suspension and every part",
		run = function()
			local a, b = BuildRules.default(hoshi), BuildRules.default(hoshi)
			TestKit.isTrue(BuildRules.same(a, b), "defaults match")
			b.parts.Spoiler = "spoiler_gt_wing"
			TestKit.isTrue(not BuildRules.same(a, b), "different spoiler")
			b = BuildRules.default(hoshi)
			b.paint.finish = "Matte"
			TestKit.isTrue(not BuildRules.same(a, b), "different finish")
			b = BuildRules.default(hoshi)
			b.suspension = "Slammed"
			TestKit.isTrue(not BuildRules.same(a, b), "different suspension")
		end,
	},
	{
		name = "every choice offered to players is accepted, factory part first",
		run = function()
			for _, vehicle in VehicleConfig do
				for _, slot in vehicle.slots do
					local choices = PartRules.list(vehicle, slot)
					if #choices > 0 then
						TestKit.equal(choices[1].id, vehicle.stockParts[slot], "first choice")
					end
					for _, part in choices do
						local result = BuildRules.parse(
							{ paint = PAINT, suspension = "Stock", parts = { [slot] = part.id } },
							vehicle
						)
						TestKit.isTrue(result.ok, `{part.id} on {vehicle.id}`)
					end
				end
			end
			TestKit.isTrue(#PartRules.list(hoshi, "Wheels") > 1, "there is a choice of wheels")
			TestKit.isTrue(#PartRules.list(hoshi, "Spoiler") > 1, "there is a choice of spoilers")
			TestKit.isTrue(next(PartConfig) ~= nil, "there are parts")
		end,
	},
}
