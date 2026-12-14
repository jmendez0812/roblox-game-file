--[[
	Decides which parts a vehicle can take. Used by the server to judge requests and by the
	interface to list choices, so players are only offered what the server accepts.
]]

local PartConfig = require("../Config/PartConfig")
local Types = require("../Types")

local PartRules = {}

-- A slot can be customized once its factory part is in the catalogue. Until then that area
-- is still modelled as part of the body, and a new part would overlap it.
function PartRules.isCustomizable(definition: Types.VehicleDefinition, slot: string): boolean
	return table.find(definition.slots, slot :: Types.PartSlot) ~= nil
		and definition.stockParts[slot] ~= nil
end

function PartRules.fits(part: Types.PartDefinition, definition: Types.VehicleDefinition): boolean
	if not table.find(definition.slots, part.slot) then
		return false
	end
	for _, tag in part.fits do
		if table.find(definition.fitmentTags, tag) then
			return true
		end
	end
	return false
end

-- Every part the vehicle can take in `slot`: the factory part first, then by name.
function PartRules.list(definition: Types.VehicleDefinition, slot: string): { Types.PartDefinition }
	local choices: { Types.PartDefinition } = {}
	if not PartRules.isCustomizable(definition, slot) then
		return choices
	end

	for _, part in PartConfig do
		if part.slot == slot and PartRules.fits(part, definition) then
			table.insert(choices, part)
		end
	end
	local stockId = definition.stockParts[slot]
	table.sort(choices, function(a, b)
		if (a.id == stockId) ~= (b.id == stockId) then
			return a.id == stockId
		end
		return a.displayName < b.displayName
	end)
	return choices
end

return PartRules
