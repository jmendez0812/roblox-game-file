--[[
	Names places in the world, and reads and writes coordinates as text. Pure calculations.
]]

export type Room = { id: string, name: string, min: { number }, max: { number } }
export type Coordinates = { x: number, y: number, z: number }

-- Further out than any part of the world, so typing mistakes are caught.
local MAX_COORDINATE = 10000

local PlaceRules = {}

-- The room that holds a position given in the garage's own coordinates.
function PlaceRules.roomAt(rooms: { Room }, x: number, y: number, z: number): Room?
	for _, room in rooms do
		-- Outdoor areas have no height. Their ceiling is whatever is above the player.
		local top = if room.max[2] > room.min[2] then room.max[2] else math.huge
		if
			x >= room.min[1]
			and x <= room.max[1]
			and z >= room.min[3]
			and z <= room.max[3]
			and y >= room.min[2] - 4
			and y <= top
		then
			return room
		end
	end
	return nil
end

function PlaceRules.isUsable(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) <= MAX_COORDINATE
end

-- The text a developer pastes to go to a spot.
function PlaceRules.toCommand(x: number, y: number, z: number): string
	return string.format("/teleport %.1f %.1f %.1f", x, y, z)
end

-- Accepts "/teleport 1 2 3", "1 2 3" and "1, 2, 3".
function PlaceRules.parse(text: unknown): Coordinates?
	if type(text) ~= "string" or #text > 120 then
		return nil
	end
	local rest = string.gsub(text, "^%s*/%a+", "")
	local found: { number } = {}
	for word in string.gmatch(rest, "[^%s,]+") do
		local value = tonumber(word)
		if not value or not PlaceRules.isUsable(value) then
			return nil
		end
		table.insert(found, value)
	end
	if #found ~= 3 then
		return nil
	end
	return { x = found[1], y = found[2], z = found[3] }
end

return PlaceRules
