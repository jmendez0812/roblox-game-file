-- Coordinates are in the garage's local space, just inside the five showroom entrances.
local Workshop = {}
Workshop.stations = {
	Wheels = { x = -80, z = 67, label = "Wheels", color = "#4099EF" },
	Paint = { x = -80, z = -29, label = "Paint", color = "#EDBA35" },
	Suspension = { x = 80, z = -53, label = "Suspension", color = "#B16CE9" },
	Aero = { x = 80, z = 19, label = "Body & aero", color = "#36CC90" },
	Exhaust = { x = 80, z = 67, label = "Exhaust", color = "#EE5047" },
} :: { [string]: { x: number, z: number, label: string, color: string } }

function Workshop.department(slot: string): string
	return if slot == "Wheels" or slot == "Exhaust" then slot else "Aero"
end

-- The path follows the aisles. Several body parts share a single collection stop.
function Workshop.route(old: any, new: any): { string }
	local needed: { [string]: boolean } = {}
	for slot, id in new.parts do
		if id ~= old.parts[slot] then
			local dept = Workshop.department(slot)
			needed[dept] = true
		end
	end
	needed.Paint = old.paint.colorHex ~= new.paint.colorHex or old.paint.finish ~= new.paint.finish
	needed.Suspension = old.suspension ~= new.suspension
	local route = {}
	for _, id in { "Wheels", "Paint", "Suspension", "Aero", "Exhaust" } do
		if needed[id] then
			table.insert(route, id)
		end
	end
	return route
end
return Workshop
