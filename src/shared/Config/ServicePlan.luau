-- Heights are measured from the tire plane, independent of bay elevation.
local Plan = {
	fullHeight = 4.15,
	speed = 2.65,
	duration = 2.1,
	manualTimeout = 45,
}
export type Step = { kind: string, mount: string, height: number, side: string }
local aero = {
	Hood = { "Hood", "side" },
	FrontBumper = { "FrontBumper", "front" },
	RearBumper = { "RearBumper", "rear" },
	Spoiler = { "Spoiler", "rear" },
	SideSkirts = { "SideSkirts", "side" },
}
function Plan.steps(before: any, after: any): { Step }
	local steps: { Step } = {}
	local function add(kind: string, mount: string, height: number, side: string)
		table.insert(steps, { kind = kind, mount = mount, height = height, side = side })
	end
	if
		before.paint.colorHex ~= after.paint.colorHex
		or before.paint.finish ~= after.paint.finish
	then
		add("Paint", "FrontRightWheel", 0, "panel")
	end
	for _, slot in { "Hood", "SideSkirts", "FrontBumper", "RearBumper", "Spoiler" } do
		if before.parts[slot] ~= after.parts[slot] then
			local spec = aero[slot]
			add("Aero", spec[1], 0, spec[2])
		end
	end
	if before.parts.Wheels ~= after.parts.Wheels then
		add("Wheels", "FrontRightWheel", 0.94, "side")
	end
	if before.suspension ~= after.suspension then
		add("Suspension", "RearRightWheel", 1.95, "side")
	end
	if before.parts.Exhaust ~= after.parts.Exhaust then
		add("Exhaust", "Exhaust", Plan.fullHeight, "rear")
	end
	return steps
end
return Plan
