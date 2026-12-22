-- Dress only occupied bays. All distances are relative to the car's parking pad.
local Station = {}
local steel = Color3.fromHex("8994A1")
local charcoal = Color3.fromHex("212831")
local rubber = Color3.fromHex("10151C")
local red = Color3.fromHex("AF3036")

local function equipment(bay: BasePart)
	local kit = Instance.new("Model")
	kit.Name = "ServiceCart"
	local origin = bay.CFrame * CFrame.new(-8.3, bay.Size.Y / 2, 4.6) * CFrame.Angles(0, -0.42, 0)
	local function part(name: string, size: Vector3, frame: CFrame, color: Color3, round: boolean?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = size.Magnitude > 1
		p.Material = if color == rubber then Enum.Material.Rubber else Enum.Material.Metal
		p.Color = color
		if round then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Size = size
		p.CFrame = origin * frame
		p.Parent = kit
		return p
	end
	local v = Vector3.new
	local at = CFrame.new
	local up = CFrame.Angles(0, 0, math.pi / 2)
	for _, x in { -1.43, 1.43 } do
		for _, z in { -0.72, 0.72 } do
			part("Caster", v(0.26, 0.49, 0.49), at(x, 0.245, z), rubber, true)
			part("Fork", v(0.33, 0.33, 0.2), at(x, 0.41, z), steel)
		end
	end
	part("Cabinet", v(3.6, 2.48, 1.94), at(0, 1.72, 0), charcoal)
	for i = 0, 4 do
		local y = 0.76 + i * 0.48
		part("Drawer", v(3.38, 0.425, 0.1), at(0, y, -0.99), red)
		part("Pull", v(3, 0.065, 0.13), at(0, y + 0.12, -1.09), steel)
	end
	part("Bench", v(3.78, 0.16, 2.08), at(0, 3, 0), steel).Material = Enum.Material.DiamondPlate
	part("Mat", v(3.4, 0.046, 1.8), at(0, 3.1, 0), rubber)
	part("Rail", v(2.1, 0.08, 0.42), at(-0.48, 3.17, -0.44), red)
	for i = 0, 5 do
		local d = 0.15 + i * 0.026
		local h = 0.24 + i * 0.035
		part("Socket", v(h, d, d), at(-1.32 + i * 0.335, 3.2 + h / 2, -0.44) * up, steel, true)
		part(
			"Bore",
			v(0.01, d * 0.63, d * 0.63),
			at(-1.32 + i * 0.335, 3.2 + h, -0.44) * up,
			rubber,
			true
		)
	end
	part("TorqueWrench", v(1.9, 0.09, 0.09), at(-0.28, 3.21, 0.28), steel, true)
	part("Grip", v(0.69, 0.17, 0.17), at(0.58, 3.21, 0.28), rubber, true)
	part("Ratchet", v(0.18, 0.32, 0.32), at(-1.25, 3.21, 0.28) * up, steel, true)
	part("Fluid", v(0.87, 0.45, 0.45), at(1.36, 3.56, 0.27) * up, red, true)
	part("Cap", v(0.14, 0.25, 0.25), at(1.36, 4.06, 0.27) * up, rubber, true)
	origin *= at(0, 0, 3.25)
	part("Receiver", v(2.7, 1.3, 1.3), at(0, 1, 0), red, true)
	for _, side in { -1, 1 } do
		part("Band", v(0.11, 1.33, 1.33), at(side * 0.9, 1, 0), steel, true)
		part("Foot", v(0.24, 0.52, 0.85), at(side * 0.9, 0.26, 0), rubber)
	end
	part("Motor", v(1.48, 0.77, 0.77), at(-0.26, 1.97, 0), charcoal, true)
	for i = 1, 5 do
		part("CoolingFin", v(0.065, 0.88, 0.88), at(-0.95 + i * 0.16, 1.97, 0), steel, true)
	end
	part("Regulator", v(0.24, 0.88, 0.24), at(0.88, 1.8, 0), charcoal)
	local dial = at(0.88, 2.35, 0) * CFrame.Angles(0, math.pi / 2, 0)
	part("Gauge", v(0.28, 0.64, 0.64), dial, steel, true)
	part("Face", v(0.02, 0.52, 0.52), dial * at(0.15, 0, 0), Color3.fromHex("F6ECCD"), true)
	part(
		"Needle",
		v(0.025, 0.24, 0.04),
		dial * at(0.17, 0.07, 0.065) * CFrame.Angles(0.7, 0, 0),
		red
	)
	local hose = part("Line", v(0.12, 0.12, 0.12), at(0.88, 1.94, -0.17), rubber)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent = hose
	b.Parent = hose
	b.Position = v(-1.67, -0.28, -0.58)
	a.Axis = v(0, -1, 0)
	b.Axis = v(0, 1, 0)
	local loop = Instance.new("Beam")
	loop.Attachment0 = a
	loop.Attachment1 = b
	loop.CurveSize0 = 1.9
	loop.CurveSize1 = 1.9
	loop.Width0 = 0.11
	loop.Width1 = 0.11
	loop.Color = ColorSequence.new(rubber)
	loop.FaceCamera = true
	loop.Parent = hose
	for _, offset in { v(0, 6, -6), v(-5, 6, 6), v(3, 5, 7) } do
		local anchor = part(
			"TaskLight",
			v(0.1, 0.1, 0.1),
			origin:ToObjectSpace(bay.CFrame * at(offset)),
			steel
		)
		anchor.Transparency = 1
		local light = Instance.new("PointLight")
		light.Range = 15
		light.Brightness = 1.15
		light.Color = Color3.fromHex("EAF3FF")
		light.Shadows = false
		light.Parent = anchor
	end
	kit.Parent = bay
end

function Station.assign(bay: BasePart, player: Player, car: Model, name: string)
	local stripes: { [BasePart]: Color3 } = {}
	local board: TextLabel? = nil
	local number = 0
	local rigs = workspace.Garage:FindFirstChild("InspectionRigs")
	if rigs then
		for _, part in rigs:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("BayName") == bay.Name then
				if part.Name == "BayNumber" then
					number = part:GetAttribute("Number")
					board = part:FindFirstChildWhichIsA("TextLabel", true)
				else
					stripes[part] = part.Color
				end
			end
		end
	end
	bay:SetAttribute("OwnerUserId", player.UserId)
	car:SetAttribute("BayNumber", number)
	local original = if board then board.Text else ""
	if board then
		board.Text = string.format("%02d   /   %s\n%s", number, player.DisplayName, name)
	end
	local function paint()
		local color = Color3.fromHex(car:GetAttribute("PaintColor") :: string)
		for part in stripes do
			part.Color = color:Lerp(Color3.new(1, 1, 1), 0.15)
		end
	end
	paint()
	local changed = car:GetAttributeChangedSignal("PaintColor"):Connect(paint)
	equipment(bay)
	return function()
		changed:Disconnect()
		bay:SetAttribute("OwnerUserId", nil)
		for part, color in stripes do
			part.Color = color
		end
		if board then
			board.Text = original
		end
		local kit = bay:FindFirstChild("ServiceCart")
		if kit then
			kit:Destroy()
		end
	end
end
return Station
