-- Kinematic two-post lift. The frame and carriage live outside the vehicle,
-- so cameras, vehicle bounds, part previews and showcase clones stay unchanged.
local Rig = {}
local v = Vector3.new
local at = CFrame.new
local steel = Color3.fromHex("8995A1")
local blue = Color3.fromHex("184C80")
local dark = Color3.fromHex("151E2B")
local yellow = Color3.fromHex("F0A62C")
local green = Color3.fromHex("58E3AC")

function Rig.new(bay: BasePart)
	local base = bay.CFrame * at(0, bay.Size.Y / 2, 0)
	-- Some authored pads already have a decorative two-post or scissor prop.
	-- Keep the display props at unused parking spaces.
	for _, obj in workspace.Garage:GetDescendants() do
		if obj:IsA("Model") and obj.Name:match("^PRP_Lobby_.*Lift_%d+$") then
			local center = obj:GetBoundingBox()
			local pt = base:PointToObjectSpace(center.Position)
			if math.abs(pt.X) < 3 and math.abs(pt.Z) < 3 then
				obj:Destroy()
			end
		end
	end
	local frame = Instance.new("Model")
	frame.Name = "HydraulicLift"
	frame.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local deck = Instance.new("Model")
	deck.Name = "Carriage"
	deck.Parent = frame
	local function part(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mobile: boolean?,
		round: boolean?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Color = color
		p.Material = Enum.Material.Metal
		if round then
			p.Shape = Enum.PartType.Cylinder
		end
		p.CFrame = base * cf
		p.Parent = if mobile then deck else frame
		return p
	end
	local arms = {}
	local floor = -base.Position.Y
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	for _, s in { -1, 1 } do
		local x = s * 5.92
		if floor < -0.4 then
			local runway = part("Runway", v(2, -floor, 14), at(2.75 * s, floor / 2, 0), dark)
			runway.Material = Enum.Material.DiamondPlate
			runway.CanCollide = true
			runway.CanQuery = true
			for _, endSign in { -1, 1 } do
				local ramp = part(
					"Approach",
					v(2, 0.14, 3.35),
					at(s * 2.75, floor / 2, endSign * 8.5)
						* CFrame.Angles(endSign * math.atan(-floor / 3), 0, 0),
					steel
				)
				ramp.Material = Enum.Material.DiamondPlate
				ramp.CanCollide = true
				ramp.CanQuery = true
			end
			part("Edge", v(0.08, 0.05, 13.95), at(s * 3.66, 0.015, 0), yellow)
		end
		part("Foot", v(1.55, 0.18, 2.14), at(x, floor + 0.09, 0), dark)
		for _, dx in { -0.6, 0.6 } do
			for _, dz in { -0.84, 0.84 } do
				part(
					"AnchorBolt",
					v(0.11, 0.21, 0.21),
					at(x + dx, floor + 0.22, dz) * upright,
					steel,
					false,
					true
				)
			end
		end
		part("EndCap", v(0.96, 0.18, 1.24), at(x, 9, 0), dark)
		part("Column", v(0.84, 9 - floor, 1.13), at(x, (9 + floor) / 2, 0), blue)
		part("Guide", v(0.14, 8.7 - floor, 0.59), at(x - s * 0.46, (8.7 + floor) / 2, 0), steel)
		part("Barrel", v(4.5, 0.39, 0.39), at(x, 6.54, -0.77) * upright, dark, false, true)
		part("Gland", v(0.22, 0.45, 0.45), at(x, 4.32, -0.77) * upright, yellow, false, true)
		part("Ram", v(4.25, 0.22, 0.22), at(x, 2.81, -0.77) * upright, steel, true, true)
		-- Hydraulic feed and the return hose bend with the travelling carriage.
		local manifold = part("Manifold", v(0.42, 0.55, 0.56), at(x + s * 0.59, 7.91, 0), dark)
		local union = part(
			"HoseUnion",
			v(0.24, 0.19, 0.19),
			at(x + s * 0.72, 1.02, 0) * upright,
			steel,
			true,
			true
		)
		local supply = Instance.new("Attachment")
		supply.Axis = v(s, 0, 0)
		supply.Position = v(s * 0.2, 0, 0)
		supply.Parent = manifold
		local returnPort = Instance.new("Attachment")
		returnPort.Axis = v(-1, 0, 0)
		returnPort.Parent = union
		local hose = Instance.new("Beam")
		hose.Name = "PressureLine"
		hose.Attachment0 = supply
		hose.Attachment1 = returnPort
		hose.Width0 = 0.115
		hose.Width1 = 0.115
		hose.CurveSize0 = 0.74
		hose.CurveSize1 = 1.15
		hose.FaceCamera = true
		hose.Color = ColorSequence.new(Color3.fromHex("10151B"))
		hose.Parent = manifold
		part("ValveBlock", v(0.36, 0.54, 0.73), at(x + s * 0.64, 0.73, 0), steel, true)
		for _, y in { 4.67, 8.34 } do
			part("CylinderBand", v(0.13, 0.46, 0.46), at(x, y, -0.77) * upright, steel, false, true)
		end
		for i = 1, 7 do
			part("LockNotch", v(0.38, 0.11, 0.055), at(x, 1.25 + i * 0.56, 0.58), dark)
		end
		part("Crosshead", v(1.19, 0.87, 2.04), at(x, 0.64, 0), blue, true)
		part("SafetyStripe", v(1.22, 0.12, 2.07), at(x, 0.83, 0), yellow, true)
		for _, z in { -1, 1 } do
			local arm = part("SwingArm", v(0.48, 0.27, 4), CFrame.identity, yellow, true)
			local sleeve =
				part("TelescopingSleeve", v(0.61, 0.36, 2), CFrame.identity, yellow, true)
			local collar = part("SleeveCollar", v(0.64, 0.39, 0.15), CFrame.identity, dark, true)
			part("PivotBolt", v(0.19, 0.4, 0.4), at(x, 1.14, 0.56 * z) * upright, steel, true, true)
			local pad = part("Contact", v(0.18, 0.83, 0.83), CFrame.identity, dark, true, true)
			pad.Material = Enum.Material.Rubber
			local pin = part("Adjuster", v(0.35, 0.33, 0.33), CFrame.identity, steel, true, true)
			table.insert(arms, function(car: Model?)
				local mountName = (if z < 0 then "Front" else "Rear")
					.. (if s < 0 then "Left" else "Right")
					.. "Wheel"
				local root = car and car.PrimaryPart
				local mount = root and root:FindFirstChild(mountName)
				local axle = if mount and mount:IsA("Attachment")
					then base:PointToObjectSpace(mount.WorldPosition)
					else v(2.7 * s, 1.2, z * 5)
				local contact = if root
					then math.clamp(
						base:PointToObjectSpace(root.Position).Y - root.Size.Y / 2,
						0.42,
						1.7
					)
					else 0.72
				local b = v(axle.X * 0.8, 0.26, axle.Z * 0.56)
				local a = v(x, 0.48, z * 0.56)
				arm.Size = v(0.5, 0.28, (b - a).Magnitude)
				arm.CFrame = base * CFrame.lookAt((a + b) / 2, b)
				arm.Color = steel
				local span = arm.Size.Z
				sleeve.Size = v(0.61, 0.36, span * 0.55)
				sleeve.CFrame = arm.CFrame * at(0, 0, span * 0.225)
				collar.CFrame = arm.CFrame * at(0, 0, -span * 0.05)
				local height = math.max(0.08, contact - 0.26)
				pin.Size = v(height, 0.33, 0.33)
				pin.CFrame = base * at(b.X, 0.2 + height / 2, b.Z) * upright
				pad.CFrame = base * at(b.X, contact - 0.08, b.Z) * upright
			end)
		end
	end
	local function align(car: Model?)
		for _, adjust in arms do
			adjust(car)
		end
		deck.WorldPivot = base
	end
	align(nil)
	-- Flush trench drain behind each car, outside the wheel runways.
	local drain = part("DrainFrame", v(5.2, 0.028, 0.52), at(0, floor + 0.014, 9.6), steel)
	drain.Material = Enum.Material.DiamondPlate
	part("DrainChannel", v(5, 0.021, 0.32), at(0, floor + 0.03, 9.6), dark)
	for i = -7, 7 do
		part("DrainBar", v(0.055, 0.022, 0.34), at(i * 0.33, floor + 0.041, 9.6), steel)
	end
	local panel = part("Console", v(1.34, 1.83, 0.5), at(-5.92, 3.4 + floor, -1.23), dark)
	local lamp = part("Status", v(1.07, 0.16, 0.1), at(-5.92, 3.96 + floor, -1.52), green)
	lamp.Material = Enum.Material.Neon
	for i, color in { green, Color3.fromHex("EB513D") } do
		part(
			"Switch",
			v(0.14, 0.32, 0.32),
			at(-5.92, 3.97 + floor - i * 0.53, -1.56) * CFrame.Angles(0, math.pi / 2, 0),
			color,
			false,
			true
		)
	end
	local display = part("Readout", v(1.98, 0.58, 0.18), at(-5.92, 4.69 + floor, -1.28), dark)
	local gui = Instance.new("SurfaceGui")
	gui.CanvasSize = Vector2.new(280, 80)
	gui.LightInfluence = 0
	gui.Parent = display
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.95, 0.85)
	label.Position = UDim2.fromScale(0.025, 0.075)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.BackgroundTransparency = 1
	label.Parent = gui
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LiftControl"
	prompt.ObjectText = "Hydraulic lift"
	prompt.MaxActivationDistance = 7
	prompt.HoldDuration = 0.38
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Enabled = false
	prompt.Parent = panel
	local function state(name: string, enabled: boolean)
		frame:SetAttribute("State", name)
		lamp.Color = if name == "Lowered"
			then green
			elseif name == "Raised" then Color3.fromHex("52CFFF")
			else yellow
		label.Text = string.upper(name)
		label.TextColor3 = lamp.Color
		prompt.ActionText = if name == "Lowered" then "Raise car" else "Lower car"
		prompt.Enabled = enabled
	end
	state("Lowered", false)
	frame.Parent = bay
	return {
		base = base,
		frame = frame,
		prompt = prompt,
		align = align,
		state = state,
		move = function(height: number)
			deck:PivotTo(base + v(0, height, 0))
			frame:SetAttribute("Height", height)
		end,
	}
end
return Rig
