--[[
	Decides whether a value is a legal build for a vehicle. The server runs this on
	everything a client sends, so it must accept any input without throwing.
]]

local PaintRules = require("./PaintRules")
local PartConfig = require("../Config/PartConfig")
local PartRules = require("./PartRules")
local Types = require("../Types")

local BuildRules = {}

function BuildRules.default(definition: Types.VehicleDefinition): Types.VehicleBuild
	return {
		vehicleId = definition.id,
		paint = table.clone(definition.defaultPaint),
		parts = table.clone(definition.stockParts),
		suspension = definition.defaultSuspension,
	}
end

-- Returns a clean, complete build or a stable error code. Slots that are not mentioned get
-- their factory part. The vehicle comes from `definition`, never from the request.
function BuildRules.parse(
	value: unknown,
	definition: Types.VehicleDefinition
): Types.RemoteResult<Types.VehicleBuild>
	if type(value) ~= "table" then
		return { ok = false, error = "InvalidBuild" }
	end

	local paint = PaintRules.parse((value :: any).paint)
	if not paint.ok then
		return paint
	end

	local suspension = (value :: any).suspension
	if not table.find(definition.suspensionPresets, suspension) then
		return { ok = false, error = "InvalidSuspension" }
	end

	local requested = (value :: any).parts
	if type(requested) ~= "table" then
		return { ok = false, error = "InvalidParts" }
	end

	local build = BuildRules.default(definition)
	build.paint = paint.value
	build.suspension = suspension
	-- Stops at the first bad entry, so an oversized table costs no more than a valid one.
	for slot, partId in requested :: { [unknown]: unknown } do
		if type(slot) ~= "string" or not PartRules.isCustomizable(definition, slot) then
			return { ok = false, error = "InvalidSlot" }
		end
		local part = if type(partId) == "string" then PartConfig[partId] else nil
		if not part or part.slot ~= slot then
			return { ok = false, error = "InvalidPart" }
		end
		if not PartRules.fits(part, definition) then
			return { ok = false, error = "PartDoesNotFit" }
		end
		build.parts[slot] = part.id
	end
	return { ok = true, value = build }
end

-- Compares two complete builds of the same vehicle.
function BuildRules.same(a: Types.VehicleBuild, b: Types.VehicleBuild): boolean
	if a.paint.colorHex ~= b.paint.colorHex or a.paint.finish ~= b.paint.finish then
		return false
	end
	if a.suspension ~= b.suspension then
		return false
	end
	for slot, partId in a.parts do
		if b.parts[slot] ~= partId then
			return false
		end
	end
	return true
end

return BuildRules
