-- Dress only occupied bays. All distances are relative to the car's parking pad.
local Station = {}
local scanner = require("./ScanStation")

local function display(screen: BasePart, bay: BasePart, car: Model, name: string)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "DiagnosticDisplay"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(560, 320)
	gui.LightInfluence = 0
	gui.MaxDistance = 42
	gui.Parent = screen
	local function line(label: string, y: number, h: number, color: string)
		local row = Instance.new("TextLabel")
		row.Size = UDim2.fromOffset(520, h)
		row.Position = UDim2.fromOffset(20, y)
		row.BackgroundTransparency = 1
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.fromHex(color)
		row.Font = Enum.Font.Code
		row.TextSize = h * 0.72
		row.Text = label
		row.Parent = gui
		return row
	end
	line(
		string.format("BAY %02d    /    SERVICE LINK", tonumber(car:GetAttribute("BayNumber")) or 0),
		16,
		36,
		"7FE6F3"
	)
	line(name, 67, 55, "EEF6FA")
	line("HYDRAULIC PLATFORM", 150, 30, "91ABBA")
	local status = line("ONLINE", 185, 58, "A1EBAC")
	status.Name = "Readout"
	local finish = line("", 266, 34, "DDDFE8")
	local function update()
		local rig = bay:FindFirstChild("HydraulicLift")
		local state = if rig then tostring(rig:GetAttribute("State")) else "Online"
		status.Text = string.upper(state)
		status.TextColor3 = Color3.fromHex(
			if state == "Lowered" then "A1EBAC" elseif state == "Raised" then "69CAFF" else "FFC45A"
		)
		finish.Text = "BODY FINISH    /    #"
			.. tostring(car:GetAttribute("PaintColor")):gsub("^#", "")
	end
	update()
	return update
end
local steel = Color3.fromHex("8994A1")
local charcoal = Color3.fromHex("212831")
local rubber = Color3.fromHex("10151C")
local red = Color3.fromHex("AF3036")

-- Fine horizontal grain on top of a reflective metal face. A single gradient
-- per drawer keeps the brushed highlights independent of its width.
local function brushed(face: BasePart)
	face.Color = Color3.fromHex("99A6AF")
	face.Material = Enum.Material.Metal
	face.Reflectance = 0.12
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BrushedFinish"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(512, 72)
	gui.LightInfluence = 1
	gui.MaxDistance = 32
	gui.Parent = face
	local layer = Instance.new("Frame")
	layer.Size = UDim2.fromScale(1, 1)
	layer.BorderSizePixel = 0
	layer.BackgroundColor3 = Color3.new(1, 1, 1)
	layer.BackgroundTransparency = 0.76
	layer.Parent = gui
	local keys = {}
	for i, level in
		{
			0.1,
			0.95,
			0.41,
			0.67,
			0.2,
			0.53,
			0.31,
			0.87,
			0.34,
			0.65,
			0.26,
			0.82,
			0.45,
			0.94,
			0.2,
			0.46,
			0.84,
			0.16,
			0.63,
			0.08,
		}
	do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / 19, Color3.new(level, level, level)))
	end
	local grain = Instance.new("UIGradient")
	grain.Rotation = 90
	grain.Color = ColorSequence.new(keys)
	grain.Parent = layer
end

local function equipment(bay: BasePart, car: Model, vehicleName: string)
	local kit = Instance.new("Model")
	kit.Name = "ServiceCart"
	local origin = bay.CFrame * CFrame.new(-8.3, -bay.Position.Y, 4.6) * CFrame.Angles(0, -0.42, 0)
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
		brushed(part("Drawer", v(3.38, 0.425, 0.1), at(0, y, -0.99), steel))
		part("Pull", v(3, 0.075, 0.13), at(0, y + 0.12, -1.09), charcoal)
		part("Latch", v(0.23, 0.09, 0.04), at(1.35, y - 0.06, -1.055), red)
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
	local base = bay.CFrame * at(0, -bay.Position.Y, 0)
	origin = base * at(8.35, 0, 4.75) * CFrame.Angles(0, 0.29, 0)
	local update = function() end
	for _, row in scanner do
		local p = part(row.name, row.size, row.frame, row.color, row.round)
		p.Material = row.material
		if p.Name == "Drawer" then
			brushed(p)
		elseif p.Name == "Telemetry" then
			update = display(p, bay, car, vehicleName)
		elseif p.Name == "Hook" then
			local start, finish = Instance.new("Attachment"), Instance.new("Attachment")
			start.Position = v(-0.12, 0, -0.16)
			finish.Position = v(-0.12, 0, 0.16)
			start.Axis = v(0, -1, -0.44)
			finish.Axis = v(0, 1, -0.44)
			start.Parent, finish.Parent = p, p
			local cable = loop:Clone()
			cable.Attachment0, cable.Attachment1 = start, finish
			cable.CurveSize0, cable.CurveSize1 = 2.65, 2.65
			cable.Parent = p
		end
	end
	origin = base
	for _, side in { -1, 1 } do
		local mat = part("AntiFatigue", v(3.56, 0.115, 3.4), at(side * 8.38, 0.0585, 1.64), rubber)
		mat.Material = Enum.Material.Rubber
		for i = -1, 1 do
			part(
				"GripRib",
				v(3.25, 0.025, 0.062),
				at(side * 8.38, 0.122, 1.64 + i * 0.29),
				charcoal
			)
		end
		local lamp = CFrame.lookAt(v(side * 5.92, 7.52, 1.38), v(side * 1.5, 2.5, 3.7))
			* CFrame.Angles(0, math.pi, 0)
		part("Bracket", v(0.27, 0.31, 0.95), at(side * 5.92, 7.52, 0.94), steel)
		part("InspectionHousing", v(0.58, 2.46, 0.29), lamp, charcoal)
		local strip =
			part("TaskLight", v(0.39, 2.25, 0.08), lamp * at(0, 0, 0.17), Color3.fromHex("ECF7FF"))
		strip.Material = Enum.Material.Neon
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Back
		light.Angle = 123
		light.Range = 13
		light.Brightness = 1.6
		light.Color = Color3.fromHex(if side == 1 then "FFE7C9" else "D8EBFF")
		light.Parent = strip
	end
	-- Soft fill from the occupied overhead inspection rails.
	local fill = part("Bounce", v(6, 0.1, 3), at(0, 9, -4), steel)
	fill.Transparency = 1
	local softbox = Instance.new("SurfaceLight")
	softbox.Face = Enum.NormalId.Bottom
	softbox.Angle = 115
	softbox.Brightness = 1.12
	softbox.Range = 14
	softbox.Color = Color3.fromHex("F5F8FF")
	softbox.Parent = fill
	kit.Parent = bay
	local rig = bay:FindFirstChild("HydraulicLift")
	local changed = if rig then rig:GetAttributeChangedSignal("State"):Connect(update) else nil
	local paint = car:GetAttributeChangedSignal("PaintColor"):Connect(update)
	return function()
		if changed then
			changed:Disconnect()
		end
		paint:Disconnect()
		kit:Destroy()
	end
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
	local cleanup = equipment(bay, car, name)
	return function()
		changed:Disconnect()
		bay:SetAttribute("OwnerUserId", nil)
		for part, color in stripes do
			part.Color = color
		end
		if board then
			board.Text = original
		end
		cleanup()
	end
end
return Station
