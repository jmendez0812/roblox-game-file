-- One client-only soundstage, isolated from the streamed showroom and garage.
local Ground = require("./ShowroomStage")
local Stage = {}
local v = Vector3.new
local at = CFrame.new
local metal = Enum.Material.Metal
local neon = Enum.Material.Neon
local steel = Color3.fromHex("303946")
local black = Color3.fromHex("10151E")
local white = Color3.fromHex("E6F4FF")
local gold = Color3.fromHex("FFBE63")
local ice = Color3.fromHex("62DAFF")
local origin = at(0, 1200, 0)

function Stage.new()
	local set = Instance.new("Model")
	set.Name = "ShowdownStudio"
	local function part(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = origin * cf
		p.Material = material or metal
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Parent = set
		return p
	end
	local floor =
		part("Graphite", v(152, 0.6, 150), at(0, -0.63, 0), steel, Enum.Material.SmoothPlastic)
	floor.Reflectance = 0.16
	part("Canopy", v(150, 1, 150), at(0, 29, 0), black)
	for i = 0, 3 do
		local wall = CFrame.Angles(0, i * math.pi / 2, 0)
		part("Cyclorama", v(112, 34, 1), wall * at(0, 14, 54), black)
		for _, y in { 1, 4, 17 } do
			part(
				"Horizon",
				v(108, 0.1, 0.1),
				wall * at(0, y, 53.4),
				if y == 1 then ice else steel,
				neon
			)
		end
	end
	local sign = part("Marquee", v(36, 4, 0.4), at(0, 9, 19), black)
	local gui = Instance.new("SurfaceGui")
	gui.CanvasSize = Vector2.new(1800, 200)
	gui.LightInfluence = 0
	gui.Parent = sign
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 108
	title.TextColor3 = white
	title.Text = "A U T O M O T I V E    /    S H O W D O W N"
	title.BackgroundTransparency = 1
	title.Parent = gui
	for _, side in { -1, 1 } do
		for i = 0, 7 do
			local cf = at(side * (19 + i * 2.4), 7, 19 - i * 1.55)
				* CFrame.Angles(0, 0, side * -0.28)
			part("Fin", v(1.83, 21, 1.2), cf, steel)
			part(
				"Edge",
				v(0.11, 20, 0.1),
				cf * at(-side * 0.81, 0, -0.63),
				if i % 3 == 0 then ice else white,
				neon
			)
		end
	end
	for _, z in { -14, 14 } do
		part("Softbox", v(36, 0.24, 1.75), at(0, 15, z), white, neon)
		part("FlyRail", v(39, 0.54, 2), at(0, 15.4, z), steel)
	end
	part("CenterLine", v(0.09, 0.025, 34), at(0, -0.31, 0), white, neon)
	local stations = {}
	for i, side in { 1, -1 } do
		local deck = at(10 * side, 0, 0)
		local pivot = origin * deck * CFrame.Angles(0, side * 0.33, 0)
		local drum = deck * at(0, -0.18, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local ring = part("Halo", v(0.25, 19.7, 19.7), drum, ice, neon)
		ring.Shape = Enum.PartType.Cylinder
		local top = part("Turntable", v(0.36, 19.3, 19.3), drum, Color3.fromHex("48515F"))
		top.Shape = Enum.PartType.Cylinder
		top.Reflectance = 0.13
		local source = part("Key", v(6, 0.18, 3), deck * at(0, 13, -2), white, neon)
		local key = Instance.new("SpotLight")
		key.Face = Enum.NormalId.Bottom
		key.Range = 24
		key.Angle = 84
		key.Color = white
		key.Parent = source
		local rim = part("Rim", v(12, 0.28, 0.28), deck * at(0, 5, 11), ice, neon)
		local wash = Instance.new("SurfaceLight")
		wash.Range = 19
		wash.Angle = 112
		wash.Face = Enum.NormalId.Front
		wash.Parent = rim
		local fill = part("Bounce", v(8, 1, 0.12), deck * at(0, 5, -13), white)
		fill.Transparency = 1
		local front = Instance.new("SurfaceLight")
		front.Face = Enum.NormalId.Back
		front.Angle = 110
		front.Range = 26
		front.Color = white
		front.Parent = fill
		local haze = Instance.new("ParticleEmitter")
		haze.Texture = "rbxasset://textures/particles/smoke_main.dds"
		haze.Rate = 2
		haze.Lifetime = NumberRange.new(2, 3)
		haze.Speed = NumberRange.new(0.4, 0.8)
		haze.Size = NumberSequence.new(4, 8)
		haze.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.945),
			NumberSequenceKeypoint.new(1, 1),
		})
		haze.Parent = rim
		local level = 0.15
		local accent = ice
		stations[i] = {
			pivot = pivot,
			emitter = top,
			paint = function(model: Model)
				local paint = Color3.fromHex(tostring(model:GetAttribute("PaintColor") or "80DAFF"))
				accent = paint:Lerp(white, 0.25)
				haze.Color = ColorSequence.new(accent)
			end,
			light = function(value: number, win: number, dt: number, reduced: boolean)
				level += (value - level) * (if reduced then 1 else 1 - math.exp(-dt * 6))
				local tint = accent:Lerp(gold, win)
				ring.Color = tint:Lerp(black, 1 - level)
				rim.Color = ring.Color
				wash.Color = tint
				wash.Brightness = level * 2.1
				key.Brightness = level * 3.4
				front.Brightness = 0.44 + level * 1.75
				haze.Enabled = not reduced and level > 0.65
			end,
		}
	end
	set.Parent = workspace
	return { model = set, origin = origin, stations = stations }
end

function Stage.mount(source: Model, station: any, primary: boolean)
	local car = source:Clone()
	car.Name = if primary then "ShowdownEntry" else "ComparisonEntry"
	for _, p in car:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		elseif p:IsA("ProximityPrompt") or p:IsA("BaseScript") then
			p:Destroy()
		end
	end
	Ground.ground(car)
	car:PivotTo(station.pivot)
	station.paint(car)
	car.Parent = workspace
	return car
end
return Stage
