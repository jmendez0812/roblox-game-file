--[[
	Decides which vehicles a player may use. The server judges requests with it and the interface
	lists choices with it, so players are only offered what the server accepts.

	Until player profiles exist (Phase 5), nobody owns more than the Starter vehicles.
]]

local GameConfig = require("../Config/GameConfig")
local PlaytestConfig = require("../Config/PlaytestConfig")
local Types = require("../Types")
local VehicleConfig = require("../Config/VehicleConfig")

local VehicleAccess = {}

function VehicleAccess.canUse(definition: Types.VehicleDefinition): boolean
	return definition.unlock.kind == "Starter" or PlaytestConfig.unlockAllVehicles
end

local function price(definition: Types.VehicleDefinition): number
	local unlock = definition.unlock
	return if unlock.kind == "Purchase" then unlock.price else 0
end

-- Every vehicle the player may use, the cheapest first, so a Starter leads.
function VehicleAccess.list(): { Types.VehicleDefinition }
	local choices: { Types.VehicleDefinition } = {}
	for _, definition in VehicleConfig do
		if VehicleAccess.canUse(definition) then
			table.insert(choices, definition)
		end
	end
	table.sort(choices, function(a, b)
		if price(a) ~= price(b) then
			return price(a) < price(b)
		end
		local featured = GameConfig.lobby.featuredVehicleId
		if a.id == featured or b.id == featured then
			return a.id == featured and b.id ~= featured
		end
		return a.id < b.id
	end)
	return choices
end

return VehicleAccess
