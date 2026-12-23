-- Close-range cosmetics live outside the chassis. Derive frames from the actual
-- fitted mesh so preview, lift, camber and the anchored show copies all agree.
local Detail = {}
local cf, rot, v = CFrame.new, CFrame.Angles, Vector3.new
local metal, neon = Enum.Material.Metal, Enum.Material.Neon
local dark, silver, ice = "161C23", "ACB7C2", "B6E2FF"
-- Projector centre, dash screen and seat shoulder locations in factory car space.
local profiles: { [string]: any } = {
	-- The Kestrel already has its own instrument cluster, harnesses and console.
	kestrel_r = { lamp = v(2.18, 1.961, -7.69) },
	tuner_coupe_01 = {
		lamp = v(1.65, 2.17, -7.09),
		dash = v(0, 3.335, -0.97),
		shifter = v(0, 3.285, 0.18),
		seat = v(1, 3.68, 1.35),
	},
	sports_coupe_01 = {
		lamp = v(2.06, 2.17, -7.38),
		dash = v(0, 2.78, -1.35),
		shifter = v(0, 2, -0.16),
		seat = v(0.98, 3.02, 1.68),
	},
	offroad_pickup_01 = {
		lamp = v(2.31, 3.24, -8.78),
		dash = v(0, 4.19, -2.07),
		shifter = v(0, 3.5, -0.74),
		seat = v(1.2, 4.98, 0.99),
	},
	hypercar_01 = {
		lamp = v(2.12, 1.47, -7.59),
		dash = v(0, 1.98, -1.11),
		shifter = v(0, 1.2, -0.02),
		seat = v(0.95, 2.12, 1.54),
	},
	muscle_coupe_01 = {
		lamp = v(2.02, 1.845, -8.44),
		dash = v(0, 2.08, -0.41),
		shifter = v(0, 1.3, 0.45),
		seat = v(0.95, 2.22, 2.14),
	},
}

local function group(parent: Folder, anchor: BasePart, origin: CFrame, scale: number)
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local frames: { CFrame } = {}
	local last: CFrame? = nil
	local function add(
		name: string,
		size: Vector3,
		pose: CFrame,
		hex: string,
		material: Enum.Material,
		cylinder: boolean?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CastShadow = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		if cylinder then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Color = Color3.fromHex(hex)
		p.Material = material
		p.Size = size * scale
		local offset = origin * (pose.Rotation + pose.Position * scale)
		p.CFrame = anchor.CFrame * offset
		table.insert(parts, p)
		table.insert(offsets, offset)
		p.Parent = parent
		return p
	end
	local function follow()
		local current = anchor.CFrame
		if current ~= last then
			last = current
			for i, offset in offsets do
				frames[i] = current * offset
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	return add, follow
end

-- Face depth of each cap in the authored Blender wheel, before chassis scaling.
local hubs: { [string]: number } = {
	wheels_kestrel_stock = 0.113,
	wheels_hoshi_stock = 0.15,
	wheels_apex_five = 0.07,
	wheels_bronze_eight = 0.1,
	wheels_aero_disc = 0.285,
	wheels_solvane_stock = 0.1,
	wheels_mesh_fourteen = 0.08,
	wheels_deep_dish = 0.075,
	wheels_monoblock = 0.285,
	wheels_split_seven = 0.06,
	wheels_boulder_stock = 0.14,
	wheels_beadlock_eight = 0.12,
	wheels_rally_steel = 0.12,
	wheels_canyon_five = 0.06,
}

local function wheel(folder: Folder, mesh: BasePart, weld: Weld, mount: Attachment, scale: number)
	local add, follow = group(folder, mesh, weld.C0:Inverse() * mount.CFrame, scale)
	-- A turned outer friction band, dark hat and swept drill pattern behind the existing spokes.
	add("Rotor", v(0.024, 1.208, 1.208), cf(-0.023, 0, 0), "888E92", metal, true)
	add("Hat", v(0.025, 0.645, 0.645), cf(-0.009, 0, 0), "394048", metal, true)
	for i = 0, 11 do
		local turn = rot(i * math.pi / 6, 0, 0)
		add(
			"Vent",
			v(0.015, 0.052, 0.052),
			turn * cf(-0.011, 0.537, 0),
			dark,
			Enum.Material.SmoothPlastic,
			true
		)
		add(
			"Vent",
			v(0.015, 0.045, 0.045),
			turn * cf(-0.011, 0.431, 0.069),
			dark,
			Enum.Material.SmoothPlastic,
			true
		)
	end
	add("CaliperBridge", v(0.073, 0.177, 0.412), cf(0.049, 0.54, 0), "BE2923", metal)
	add("CaliperInlay", v(0.014, 0.03, 0.238), cf(0.09, 0.545, 0), silver, metal)
	local face = hubs[tostring(mesh.Parent and mesh.Parent:GetAttribute("PartId"))]
	if face then
		add("CapRim", v(0.018, 0.156, 0.156), cf(face + 0.044, 0, 0), silver, metal, true)
		add("CapInset", v(0.012, 0.119, 0.119), cf(face + 0.056, 0, 0), dark, metal, true)
	end
	add("Valve", v(0.091, 0.045, 0.045), cf(0.349, -0.749, 0.12), dark, metal, true)
	return follow
end

local function cabin(
	folder: Folder,
	body: BasePart,
	weld: Weld,
	root: BasePart,
	id: string,
	data: any
)
	local add, follow = group(folder, body, weld.C0:Inverse() * root.PivotOffset, 1)
	local dash = data.dash
	for _, sign in { -1, 1 } do
		local lens = cf(data.lamp * v(sign, 1, 1)) * rot(-0.12, -sign * 0.06, 0)
		local source = add("Optic", v(0.01, 0.01, 0.01), lens, ice, neon)
		source.Transparency = 1
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Angle = 58
		light.Color = Color3.fromHex("D7E9FF")
		light.Range = 16
		light.Brightness = 1.45
		light.Parent = source

		if not dash then
			continue
		end
		local seat = cf(data.seat * v(sign, 1, 1)) * rot(0.17, 0, 0)
		if id == "tuner_coupe_01" then
			-- The original Hoshi has a closed upper shell under its windows.
			add("Bucket", v(1.15, 0.65, 0.36), seat * cf(0, -0.24, 0), dark, Enum.Material.Leather)
			add(
				"Headrest",
				v(0.71, 0.38, 0.34),
				seat * cf(0, 0.18, 0.02),
				dark,
				Enum.Material.Leather
			)
			for _, edge in { -1, 1 } do
				add(
					"Bolster",
					v(0.19, 0.67, 0.36),
					seat * cf(0.51 * edge, -0.29, -0.19),
					"30333B",
					Enum.Material.Leather
				)
			end
		end
		for _, edge in { -1, 1 } do
			add(
				"Harness",
				v(0.094, 0.81, 0.04),
				seat * cf(0.275 * edge, -0.29, -0.245) * rot(0, 0, -edge * 0.09),
				"A62925",
				Enum.Material.Fabric
			)
		end
	end
	if not dash then
		return follow
	end
	local screen = cf(dash)
	if id == "tuner_coupe_01" then
		add(
			"Deck",
			v(4.25, 0.078, 4.65),
			cf(0, 3.145, 1.27) * rot(-0.031, 0, 0),
			dark,
			Enum.Material.SmoothPlastic
		)
		add(
			"Dash",
			v(3.92, 0.32, 0.73),
			screen * cf(0, -0.04, -0.39),
			"292B32",
			Enum.Material.Leather
		)
		add(
			"Console",
			v(0.54, 0.162, 2.36),
			screen * cf(0, -0.195, 1.1),
			dark,
			Enum.Material.SmoothPlastic
		)
		local steering = screen * cf(-1, 0.113, 0.42)
		for n = 0, 19 do
			add(
				"Steering",
				v(0.113, 0.06, 0.06),
				steering * rot(0, 0, n * math.pi / 10) * cf(0, 0.318, 0),
				dark,
				Enum.Material.Leather
			)
		end
		add("SteeringHub", v(0.59, 0.094, 0.08), steering * cf(0, -0.035, 0), dark, metal)
		add("LowerSpoke", v(0.062, 0.26, 0.042), steering * cf(0, -0.18, 0), silver, metal)
		add(
			"Horn",
			v(0.08, 0.191, 0.191),
			steering * cf(0, -0.035, 0.04) * rot(0, math.pi / 2, 0),
			dark,
			Enum.Material.Leather,
			true
		)
		for _, side in { -1, 1 } do
			add(
				"Rocker",
				v(0.069, 0.027, 0.018),
				steering * cf(side * 0.182, -0.035, 0.042),
				silver,
				metal
			)
			local vent = screen * cf(side * 1.65, 0, -0.01)
			add("VentFrame", v(0.362, 0.171, 0.047), vent, "090E16", Enum.Material.SmoothPlastic)
			for i = -1, 1 do
				add("Louvre", v(0.32, 0.011, 0.03), vent * cf(0, i * 0.042, 0.027), "596571", metal)
			end
		end
	end
	local base = cf(data.shifter)
	add("ShiftPlate", v(0.38, 0.035, 0.5), base, silver, metal)
	add("Gaiter", v(0.29, 0.06, 0.39), base * cf(0, 0.044, 0), dark, Enum.Material.Leather)
	add(
		"Shifter",
		v(0.25, 0.061, 0.061),
		base * cf(0, 0.18, 0) * rot(0, 0, math.pi / 2),
		silver,
		metal,
		true
	)
	local knob =
		add("Knob", v(0.147, 0.16, 0.147), base * cf(0, 0.312, 0), dark, Enum.Material.Leather)
	knob.Shape = Enum.PartType.Ball
	local cluster = screen
		* cf(
			-data.seat.X,
			if id == "tuner_coupe_01" then 0.157 else 0.042,
			if id == "sports_coupe_01" then -0.055 else 0.018
		)
	add("Binnacle", v(0.612, 0.259, 0.13), cluster, dark, Enum.Material.SmoothPlastic)
	for _, sign in { -1, 1 } do
		local dial = cluster * cf(sign * 0.138, 0, 0.069)
		for i = -2, 2 do
			add(
				"DialMark",
				v(0.009, 0.02, 0.009),
				dial * rot(0, 0, i * 0.85) * cf(0, 0.071, 0.023),
				silver,
				metal
			)
		end
		local face = dial * rot(0, math.pi / 2, 0)
		add("Bezel", v(0.018, 0.203, 0.203), face, silver, metal, true)
		add(
			"Gauge",
			v(0.02, 0.175, 0.175),
			face * cf(-0.009, 0, 0),
			"081118",
			Enum.Material.SmoothPlastic,
			true
		)
		add(
			"Needle",
			v(0.013, 0.081, 0.012),
			dial * cf(0, 0, 0.025) * rot(0, 0, sign * 0.85) * cf(0, 0.032, 0),
			"EF7749",
			neon
		)
	end
	add("Instrument", v(0.58, 0.269, 0.045), screen, dark, metal)
	for i = 0, 4 do
		add(
			"Display",
			v(0.037, 0.054 + i * 0.022, 0.012),
			screen * cf(-0.205 + i * 0.078, -0.066 + i * 0.011, 0.027),
			if i == 4 then "E97644" else "61B4CE",
			neon
		)
	end
	local strip = add("Footwell", v(0.42, 0.02, 0.04), screen * cf(0, -0.24, 0), "6DA1B4", neon)
	local glow = Instance.new("PointLight")
	glow.Range = 3.8
	glow.Brightness = 0.57
	glow.Color = Color3.fromHex("FFE6CC")
	glow.Parent = strip
	return follow
end

function Detail.wheels(model: Model)
	local preview = model:FindFirstChild("Preview")
	local fitted = model:FindFirstChild("Fitted")
	return (preview and preview:FindFirstChild("Wheels"))
		or (fitted and fitted:FindFirstChild("Wheels"))
end

function Detail.create(
	model: Model,
	wheels: Instance
): { folder: Folder, wheels: Instance, paint: BasePart, update: () -> () }?
	local root = model.PrimaryPart
	local body = model:FindFirstChild("Body")
	local paint = body and body:FindFirstChild("Paint")
	local joint = paint and paint:FindFirstChildWhichIsA("Weld")
	if not root or not paint or not paint:IsA("BasePart") or not joint then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "VehicleDetail"
	folder:SetAttribute("Vehicle", model.Name)
	local follow = {}
	local id = tostring(model:GetAttribute("VehicleId") or model:GetAttribute("DisplayVehicleId"))
	local profile = profiles[id]
	local lamp = body and body:FindFirstChild("Headlight")
	if not profile and lamp and lamp:IsA("BasePart") then
		local jointLamp = lamp:FindFirstChildWhichIsA("Weld")
		if jointLamp then
			local center = root.PivotOffset:PointToObjectSpace(jointLamp.C0.Position)
			profile =
				{ lamp = v(lamp.Size.X * 0.36, center.Y, center.Z - lamp.Size.Z * 0.5 - 0.04) }
		end
	end
	if profile then
		table.insert(follow, cabin(folder, paint, joint, root, id, profile))
	end
	local largest = 0
	for _, mesh in wheels:GetChildren() do
		if mesh:IsA("BasePart") then
			largest = math.max(largest, mesh.Size.Y)
		end
	end
	local seen: { [string]: boolean } = {}
	for _, mesh in wheels:GetChildren() do
		if not mesh:IsA("BasePart") or mesh.Size.Y < largest - 0.01 then
			continue
		end
		local weld = mesh:FindFirstChildWhichIsA("Weld")
		local mount = weld and root:FindFirstChild(weld.Name)
		if weld and mount and mount:IsA("Attachment") and not seen[weld.Name] then
			seen[weld.Name] = true
			table.insert(follow, wheel(folder, mesh, weld, mount, mesh.Size.Y / 2.2))
		end
	end
	if #follow < (if profile then 5 else 4) then
		folder:Destroy()
		return nil
	end
	folder.Parent = workspace
	return {
		folder = folder,
		wheels = wheels,
		paint = paint,
		update = function()
			for _, step in follow do
				step()
			end
		end,
	}
end
return Detail
