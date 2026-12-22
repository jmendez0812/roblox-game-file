--!strict
--[[
	GarageLighting — bright, crisp, semi-realistic showroom lighting.

	1. Lighting service preset (ambient, exposure, shadows softness, time of day)
	   + post effects in Lighting: Atmosphere, Bloom (makes the Neon sign edges and
	   LED diffusers glow), ColorCorrection, SunRays. Existing effects with the same
	   names are replaced; other effects are left alone.
	2. Interior fixture lights: one invisible emitter Part with a downward
	   SurfaceLight per light point in GarageLayout.lights (generated from every
	   M_Light_Emissive diffuser: lobby hex clusters, slot strips, wing / south
	   fixtures; long strips are tiled every <= 16 studs). Shadows are off by
	   default so the interior stays even and cheap; the sun still casts shadows
	   through the doors and skylights.

	Lighting.Technology can't be set by a script: set it to Future in the
	Properties window (Lighting > Technology), or let Rojo do it (default.project.json
	sets Lighting.Technology = Future). Future gives the SurfaceLights specular
	highlights on the cars and the polished floor.

		local G = game.ReplicatedStorage.Garage
		require(G.GarageLighting).apply(garage)                 -- preset "showroom"
		require(G.GarageLighting).apply(garage, { preset = "night" })

	options:
		preset: "showroom" | "night"?   -- default "showroom"
		fixtures: boolean?              -- add the SurfaceLights (default true)
		shadows: boolean?               -- fixture shadows (default false)
		brightness: number?             -- SurfaceLight.Brightness (default 1.3)
		color: Color3?                  -- fixture colour (default 5000 K-ish white)
		lightingService: boolean?       -- touch Lighting + effects (default true)
]]

local Lighting = game:GetService("Lighting")
local Layout = require(script.Parent.GarageLayout)

local GarageLighting = {}

export type Options = {
	preset: string?,
	fixtures: boolean?,
	shadows: boolean?,
	brightness: number?,
	color: Color3?,
	lightingService: boolean?,
}

type Preset = {
	clock: number,
	brightness: number,
	ambient: Color3,
	outdoor: Color3,
	exposure: number,
	diffuse: number,
	specular: number,
	atmosphere: { density: number, offset: number, color: Color3, decay: Color3, glare: number, haze: number },
	bloom: { intensity: number, size: number, threshold: number },
	cc: { brightness: number, contrast: number, saturation: number, tint: Color3 },
	sunRays: { intensity: number, spread: number },
	fixture: number,
	wash: number, -- PointLights high on the lobby walls: its ceiling lights point down and leave them dark
}

GarageLighting.presets = {
	showroom = {
		clock = 18.45,
		brightness = 1.5,
		ambient = Color3.fromRGB(132, 141, 155), -- indoor fill: no black corners
		outdoor = Color3.fromRGB(139, 150, 171),
		exposure = -0.035,
		diffuse = 0.7,
		specular = 0.9,
		-- Clear air: a thicker haze washed the track out to white at the horizon.
		atmosphere = {
			density = 0.26,
			offset = 0.25,
			color = Color3.fromRGB(199, 212, 228),
			decay = Color3.fromRGB(106, 128, 160),
			glare = 0,
			haze = 0.2,
		},
		-- Above the brightest lit surfaces, so only Neon glows: at 1.4 the white showroom car haloed.
		bloom = { intensity = 0.32, size = 16, threshold = 1.65 },
		cc = { brightness = 0.005, contrast = 0.045, saturation = 0.035, tint = Color3.fromRGB(255, 253, 249) },
		sunRays = { intensity = 0.03, spread = 0.6 },
		fixture = 1.05,
		wash = 0.8,
	} :: Preset,
	night = {
		clock = 21.0,
		brightness = 0.6,
		ambient = Color3.fromRGB(70, 74, 86),
		outdoor = Color3.fromRGB(52, 58, 76),
		exposure = 0.35,
		diffuse = 0.45,
		specular = 0.9,
		atmosphere = {
			density = 0.24,
			offset = 0.0,
			color = Color3.fromRGB(110, 120, 150),
			decay = Color3.fromRGB(40, 46, 66),
			glare = 0,
			haze = 0.8,
		},
		bloom = { intensity = 0.9, size = 26, threshold = 1.1 },
		cc = { brightness = 0.02, contrast = 0.14, saturation = 0.1, tint = Color3.fromRGB(240, 245, 255) },
		sunRays = { intensity = 0, spread = 0.5 },
		fixture = 1.7,
		wash = 1.0,
	} :: Preset,
}

local function effect(className: string, name: string): Instance
	local old = Lighting:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local e = Instance.new(className)
	e.Name = name
	e.Parent = Lighting
	return e
end

function GarageLighting.applyService(presetName: string?)
	local p: Preset = (GarageLighting.presets :: any)[presetName or "showroom"] or GarageLighting.presets.showroom
	Lighting.ClockTime = p.clock
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = p.brightness
	Lighting.Ambient = p.ambient
	Lighting.OutdoorAmbient = p.outdoor
	Lighting.ExposureCompensation = p.exposure
	Lighting.EnvironmentDiffuseScale = p.diffuse
	Lighting.EnvironmentSpecularScale = p.specular
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	pcall(function() -- newer lighting controls; absent on older clients
		(Lighting :: any).PrioritizeLightingQuality = true
	end)

	local a = effect("Atmosphere", "GarageAtmosphere") :: Atmosphere
	a.Density = p.atmosphere.density
	a.Offset = p.atmosphere.offset
	a.Color = p.atmosphere.color
	a.Decay = p.atmosphere.decay
	a.Glare = p.atmosphere.glare
	a.Haze = p.atmosphere.haze

	local b = effect("BloomEffect", "GarageBloom") :: BloomEffect
	b.Intensity = p.bloom.intensity
	b.Size = p.bloom.size
	b.Threshold = p.bloom.threshold

	local cc = effect("ColorCorrectionEffect", "GarageColorCorrection") :: ColorCorrectionEffect
	cc.Brightness = p.cc.brightness
	cc.Contrast = p.cc.contrast
	cc.Saturation = p.cc.saturation
	cc.TintColor = p.cc.tint

	local sr = effect("SunRaysEffect", "GarageSunRays") :: SunRaysEffect
	sr.Intensity = p.sunRays.intensity
	sr.Spread = p.sunRays.spread
end

function GarageLighting.addFixtures(garage: Model, options: Options?): Folder
	local opts: Options = options or {}
	local p: Preset = (GarageLighting.presets :: any)[opts.preset or "showroom"] or GarageLighting.presets.showroom
	local old = garage:FindFirstChild("FixtureLights")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "FixtureLights"
	local origin = garage:GetPivot()
	-- A lobby built with detailed models replaces some fixtures (ReplacedFixtures: name prefixes,
	-- separated by commas), and has a SkinLights folder with a folder of emitters for each room.
	local replaced: { string } = {}
	for prefix in string.gmatch(tostring(garage:GetAttribute("ReplacedFixtures") or ""), "[^,]+") do
		table.insert(replaced, prefix)
	end
	local function isReplaced(assembly: string): boolean
		for _, prefix in replaced do
			if string.sub(assembly, 1, #prefix) == prefix then
				return true
			end
		end
		return false
	end
	local points: { { position: Vector3, size: Vector3, assembly: string, scale: number } } = {}
	-- Replaced fixtures by room: the room is the second part of the name, LGT_<Room>_...
	local skipped: { [string]: number } = {}
	for _, l in (Layout :: any).lights or {} do
		if isReplaced(l.assembly) then
			local room = string.match(l.assembly, "^LGT_([^_]+)") or ""
			skipped[room] = (skipped[room] or 0) + 1
			continue
		end
		table.insert(points, {
			position = Vector3.new(l.position[1], l.position[2], l.position[3]),
			size = Vector3.new(l.size[1], l.size[2], l.size[3]),
			assembly = l.assembly,
			scale = 1,
		})
	end
	local skinLights = garage:FindFirstChild("SkinLights")
	for _, roomFolder in if skinLights then skinLights:GetChildren() else {} do
		local emitters = {}
		for _, e in roomFolder:GetChildren() do
			if e:IsA("BasePart") then
				table.insert(emitters, e)
			end
		end
		for _, e in emitters do
			table.insert(points, {
				-- In the lobby's own space, like the layout's lights.
				position = origin:PointToObjectSpace((e :: BasePart).Position + Vector3.new(0, 0.05, 0)),
				size = (e :: BasePart).Size,
				assembly = `SkinLight_{roomFolder.Name}_{string.match(e.Name, "%d+$") or e.Name}`,
				-- A room's new fixtures give as much light in total as the ones they replace there.
				scale = math.clamp((skipped[roomFolder.Name] or 0) / #emitters, 1, 3),
			})
		end
	end
	for i, l in points do
		local pos = l.position
		local e = Instance.new("Part")
		e.Name = string.format("Light_%03d", i)
		e.Anchored = true
		e.CanCollide = false
		e.CanQuery = false
		e.CanTouch = false
		e.CastShadow = false
		e.Transparency = 1
		-- a thin plate just under the diffuser; its Bottom face emits downward
		e.Size = Vector3.new(math.max(l.size.X, 0.5), 0.05, math.max(l.size.Z, 0.5))
		e.CFrame = origin * CFrame.new(pos - Vector3.new(0, 0.05, 0))
		e:SetAttribute("Fixture", l.assembly)
		local s = Instance.new("SurfaceLight")
		s.Face = Enum.NormalId.Bottom
		s.Angle = 120
		s.Range = math.clamp(pos.Y + 8, 16, 60) -- reach the floor (lobby fixtures hang ~33 up)
		s.Brightness = (opts.brightness or p.fixture) * l.scale
		s.Color = opts.color or Color3.fromRGB(255, 248, 238)
		s.Shadows = opts.shadows == true
		s.Parent = e
		e.Parent = folder
	end
	folder.Parent = garage
	GarageLighting.addWallWash(garage, p)
	return folder
end

-- The lobby is 44 high and its fixtures hang about 33 up, pointing down: the upper walls stayed
-- black. A few soft PointLights near the top of each wall lift them. Few and wide on purpose: many
-- more lights in one place make Future lighting drop some of the fixtures.
function GarageLighting.addWallWash(garage: Model, p: Preset): Folder
	local old = garage:FindFirstChild("WallWashLights")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WallWashLights"
	local origin = garage:GetPivot()
	local n = 0
	for _, room in (Layout :: any).rooms or {} do
		if room.kind ~= "lobby" then
			continue
		end
		local min, max = room.min, room.max
		local cx, cz = (min[1] + max[1]) / 2, (min[3] + max[3]) / 2
		local hx, hz = (max[1] - min[1]) / 2 - 6, (max[3] - min[3]) / 2 - 6
		local y = room.height - 14
		local spots = {}
		for _, x in { -hx / 2, hx / 2 } do
			table.insert(spots, Vector3.new(cx + x, y, cz - hz))
			table.insert(spots, Vector3.new(cx + x, y, cz + hz))
		end
		for _, z in { -hz * 0.6, 0, hz * 0.6 } do
			table.insert(spots, Vector3.new(cx - hx, y, cz + z))
			table.insert(spots, Vector3.new(cx + hx, y, cz + z))
		end
		for _, at in spots do
			n += 1
			local e = Instance.new("Part")
			e.Name = string.format("Wash_%02d", n)
			e.Anchored = true
			e.CanCollide = false
			e.CanQuery = false
			e.CanTouch = false
			e.CastShadow = false
			e.Transparency = 1
			e.Size = Vector3.new(0.5, 0.5, 0.5)
			e.CFrame = origin * CFrame.new(at)
			local l = Instance.new("PointLight")
			l.Range = 40
			l.Brightness = p.wash
			l.Color = Color3.fromRGB(255, 244, 230)
			l.Shadows = false
			l.Parent = e
			e.Parent = folder
		end
	end
	folder.Parent = garage
	return folder
end

function GarageLighting.apply(garage: Model?, options: Options?)
	local opts: Options = options or {}
	if opts.lightingService ~= false then
		GarageLighting.applyService(opts.preset)
	end
	if garage and opts.fixtures ~= false then
		GarageLighting.addFixtures(garage, opts)
	end
end

return GarageLighting
