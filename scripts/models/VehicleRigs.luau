--[[
	The invisible Root of each vehicle: its collision box and the points parts are mounted on,
	as required by src/shared/Vehicles/ModelContract.luau.

	Positions are in studs in car space: nose toward -Z, ground at Y = 0. Body kit parts are
	modelled in the same space, so their pivot must equal the attachment for their slot.
]]

local roblox = require("@lune/roblox")

local Kit = require("../blockouts/ModelKit")

local CFrame, Instance, Vector3 = roblox.CFrame, roblox.Instance, roblox.Vector3

export type Rig = {
	x: Kit.Range,
	y: Kit.Range,
	z: Kit.Range,
	attachments: { [string]: { number } },
}

local rigs: { [string]: Rig } = {
	tuner_coupe_01 = {
		x = { -3, 3 },
		-- Starts well above the ground so the bumpers clear ramps. The wheels hold the car up.
		y = { 0.95, 4.4 },
		z = { -7.5, 7.5 },
		attachments = {
			FrontBumper = { 0, 1.45, -6.6 },
			RearBumper = { 0, 1.5, 6.6 },
			SideSkirts = { 0, 0.7, 0 },
			Spoiler = { 0, 3.17, 6.5 },
			Hood = { 0, 2.95, -4.7 },
			Exhaust = { 1.7, 0.75, 7.4 },
			FrontLeftWheel = { -2.62, 1.1, -4.5 },
			FrontRightWheel = { 2.62, 1.1, -4.5 },
			RearLeftWheel = { -2.62, 1.1, 4.5 },
			RearRightWheel = { 2.62, 1.1, 4.5 },
		},
	},
	sports_coupe_01 = {
		x = { -3.2, 3.2 },
		y = { 1, 4.2 },
		z = { -7.5, 7.6 },
		attachments = {
			FrontBumper = { 0, 1.5, -7 },
			RearBumper = { 0, 1.5, 7 },
			SideSkirts = { 0, 0.7, -0.2 },
			Spoiler = { 0, 3.1, 7.05 },
			Hood = { 0, 2.9, -4.9 },
			Exhaust = { 0, 1.36, 7.3 },
			FrontLeftWheel = { -2.77, 1.2, -5 },
			FrontRightWheel = { 2.77, 1.2, -5 },
			RearLeftWheel = { -2.77, 1.2, 4.6 },
			RearRightWheel = { 2.77, 1.2, 4.6 },
		},
	},
	offroad_pickup_01 = {
		x = { -3.4, 3.4 },
		y = { 1.8, 6.4 },
		z = { -8.6, 8.8 },
		attachments = {
			FrontBumper = { 0, 2.2, -8.6 },
			RearBumper = { 0, 2.2, 8.9 },
			SideSkirts = { 0, 1.6, 0 },
			Hood = { 0, 4.3, -6 },
			Exhaust = { 0, 1.7, 7.6 },
			Accessories = { 0, 4.4, 3.5 },
			FrontLeftWheel = { -2.98, 1.55, -5.6 },
			FrontRightWheel = { 2.98, 1.55, -5.6 },
			RearLeftWheel = { -2.98, 1.55, 5.6 },
			RearRightWheel = { 2.98, 1.55, 5.6 },
		},
	},
	-- The cyber cars, built by art/build_cars.py. These match rig() in art/cars/*.py.
	hypercar_01 = {
		x = { -3.3, 3.3 },
		y = { 0.9, 3.6 },
		z = { -8, 8 },
		attachments = {
			FrontBumper = { 0, 1.2, -7.2 },
			Spoiler = { 0, 2.75, 7.4 },
			FrontLeftWheel = { -2.95, 1.25, -5 },
			FrontRightWheel = { 2.95, 1.25, -5 },
			RearLeftWheel = { -2.95, 1.25, 4.9 },
			RearRightWheel = { 2.95, 1.25, 4.9 },
		},
	},
	muscle_coupe_01 = {
		x = { -3.4, 3.4 },
		y = { 0.95, 4.2 },
		z = { -8.3, 8.3 },
		attachments = {
			FrontBumper = { 0, 1.3, -7.4 },
			Spoiler = { 0, 3, 7.6 },
			FrontLeftWheel = { -3.05, 1.25, -5.3 },
			FrontRightWheel = { 3.05, 1.25, -5.3 },
			RearLeftWheel = { -3.05, 1.25, 4.9 },
			RearRightWheel = { 3.05, 1.25, 4.9 },
		},
	},
}

for id, car in require("../../src/shared/Config/ImportedCars") do
	local y = car.diameter / 2
	rigs[id] = {
		x = { -car.width / 2, car.width / 2 },
		y = { 0.85, car.height },
		z = { -car.length / 2, car.length / 2 },
		attachments = {
			FrontLeftWheel = { -car.frontTrack, y, car.front },
			FrontRightWheel = { car.frontTrack, y, car.front },
			RearLeftWheel = { -car.rearTrack, y, car.rear },
			RearRightWheel = { car.rearTrack, y, car.rear },
		},
	}
end

if rigs.kestrel_r then
	rigs.kestrel_r.attachments.Exhaust = { 0, 0.981, 8 }
	rigs.kestrel_r.attachments.Spoiler = { 0, 3.14, 7.6 }
end

local VehicleRigs = { rigs = rigs }

-- Gives `model` its Root, with attachments, as the PrimaryPart.
function VehicleRigs.addRoot(model: any, rig: Rig): any
	local root = Kit.block("Root", rig.x, rig.y, rig.z, { color = "#FFFFFF", transparency = 1 })
	root.Anchored = true
	root.CastShadow = false
	-- Puts the model's pivot on the ground, so placing it on a floor needs no offset.
	root.PivotOffset = CFrame.new(0, -root.CFrame.Position.Y, 0)
	root.Parent = model
	model.PrimaryPart = root

	for name, position in rig.attachments do
		local attachment: any = Instance.new("Attachment")
		attachment.Name = name
		attachment.CFrame =
			CFrame.new(Vector3.new(position[1], position[2], position[3]) - root.CFrame.Position)
		-- Wheels are modelled facing +X, so the left pair is turned around.
		if string.match(name, "LeftWheel$") then
			attachment.CFrame *= CFrame.Angles(0, math.pi, 0)
		end
		attachment.Parent = root
	end
	return root
end

-- Makes `part` cosmetic and welds it to `root` where it stands.
function VehicleRigs.attach(root: any, part: any)
	Kit.makeCosmetic(part)
	local weld: any = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = root.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
end

return VehicleRigs
