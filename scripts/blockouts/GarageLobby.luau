--[[
	The Stage 4 motorsport lobby, joined to the test track.

	The lobby's shapes come from the generated manifests in roblox/src/shared, built by the same
	GarageBlockout module that runs in Studio, so nothing about the building is repeated here. This
	adds what the game needs around it: places for cars, a spawn point, and ground outside.

	The lobby's gate stands on the track's GarageLink part. Placed there, the building's front faces
	+X, and its wings reach along Z.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local GarageSkins = require("./GarageSkins")
local Kit = require("./ModelKit")
local addCounters = require("./PartsCounters")

local CFrame, Enum, Instance, Vector3 = roblox.CFrame, roblox.Enum, roblox.Instance, roblox.Vector3

local MODULES = "roblox/src/shared"

-- The outside ground, as seen from the lobby's own origin: X across, Z toward the entrance.
local SITE = { halfWidth = 222, back = 214, pavedHalfWidth = 186, pavedBack = 176 }
-- The floors are at 0. These are lower, so nothing flickers under them.
local PAVED_TOP, GRASS_TOP = -0.08, -0.15
local FENCE_HEIGHT = 8
local FENCE_WIDTH = 1.6

-- The lobby has fewer pads than a full server has players. These are outside, beside the gate.
local OVERFLOW_PADS = { { -62, -116 }, { 62, -116 } }
local PAD_HEIGHT = 0.2

local GRASS: Kit.Style = { color = "#39452F", material = "Grass" }
local ASPHALT: Kit.Style = { color = "#4A4F55", material = "Asphalt" }
local CONCRETE: Kit.Style = { color = "#8B9198", material = "Concrete" }
local ACCENT: Kit.Style = { color = "#28B9DC", material = "Neon" }

-- Lune has no pivots on models, so these give it what the lobby's modules use.
local function addPivotSupport()
	roblox.implementMethod("Model", "GetPivot", function(model: any)
		return model.WorldPivotData or CFrame.new()
	end)
	roblox.implementMethod("Model", "PivotTo", function(model: any, target: any)
		local move = target * model:GetPivot():Inverse()
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.CFrame = move * item.CFrame
			elseif item:IsA("Model") and item.WorldPivotData then
				item.WorldPivotData = move * item.WorldPivotData
			end
		end
		model.WorldPivotData = target
	end)
	roblox.implementProperty("Model", "WorldPivot", function(model: any)
		return model:GetPivot()
	end, function(model: any, value: any)
		model.WorldPivotData = value
	end)
end

-- Loads one of the lobby's Roblox modules, and whatever it requires from the same folder.
local loaded: { [string]: any } = {}
local function load(name: string): any
	if loaded[name] == nil then
		local siblings = setmetatable({}, {
			__index = function(_, sibling)
				return sibling
			end,
		})
		local environment: any = {
			script = { Parent = siblings },
			require = load,
			workspace = Instance.new("Folder"),
		}
		for key, value in roblox :: any do
			environment[key] = value
		end
		environment.CFrame = setmetatable({ identity = CFrame.new() }, { __index = CFrame })
		environment.Vector3 = setmetatable({
			xAxis = Vector3.new(1, 0, 0),
			yAxis = Vector3.new(0, 1, 0),
			zAxis = Vector3.new(0, 0, 1),
		}, { __index = Vector3 })
		local source = fs.readFile(`{MODULES}/{name}.luau`)
		loaded[name] = luau.load(source, { debugName = name, environment = environment })()
	end
	return loaded[name]
end

-- Where a layout position facing `forward` is, as a CFrame from the lobby's origin.
local function facing(position: { number }, forward: { number }): any
	local at = Vector3.new(position[1], position[2], position[3])
	return CFrame.lookAt(at, at + Vector3.new(forward[1], forward[2], forward[3]))
end

-- An invisible marker. It cannot be touched, so the floor or lift under it holds the car.
local function marker(className: string, name: string, size: any, frame: any, parent: any): any
	local part: any = Instance.new(className :: any)
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

-- Inspection lights share the bay transform so the numbering follows parking order.
local function inspectionRig(parent: any, base: any, index: number, bayName: string)
	local steel = { color = "#202735", material = "Metal" }
	local accent = { color = if index <= 5 then "#29ABDC" else "#9660E2", material = "Neon" }
	local function beam(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		style: Kit.Style
	)
		local part = marker("Part", name, Vector3.new(w, h, d), base * CFrame.new(x, y, z), parent)
		part.Transparency = 0
		part.Material = Enum.Material[style.material]
		part.Color = roblox.Color3.fromHex(style.color)
		return part
	end
	local sign = beam("BayNumber", 0, 10.6, -8.6, 10.8, 2.2, 0.44, steel)
	sign:SetAttribute("BayName", bayName)
	sign:SetAttribute("Number", index)
	local gui = Instance.new("SurfaceGui")
	gui.CanvasSize = roblox.Vector2.new(540, 110)
	gui.LightInfluence = 0
	gui.Parent = sign
	local title = Instance.new("TextLabel")
	title.Size = roblox.UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 1
	title.FontFace = roblox.Font.fromEnum(Enum.Font.GothamBold)
	title.TextScaled = true
	title.TextWrapped = true
	title.TextColor3 = roblox.Color3.fromHex("#D9F4FF")
	title.Text = string.format(" BAY   /   %02d ", index)
	title.Parent = gui
	local function stripe(part: any)
		part:SetAttribute("BayName", bayName)
	end
	for _, side in { -1, 1 } do
		local x = side * 5.25
		stripe(beam("EndCap", x, 10.6, -8.86, 0.23, 2.2, 0.1, accent))
		beam("Channel", x, 10, 0, 0.64, 0.6, 17.4, steel)
		local lens = beam(
			"Inspection",
			x,
			9.65,
			0,
			0.48,
			0.12,
			16.7,
			{ color = "#AFBECB", material = "Neon" }
		)
		local lamp = Instance.new("SurfaceLight")
		lamp.Face = Enum.NormalId.Bottom
		lamp.Color = roblox.Color3.fromHex("#EFF4FF")
		lamp.Range = 16
		lamp.Angle = 115
		lamp.Brightness = 0.54
		lamp.Shadows = false
		lamp.Parent = lens
		beam("Edge", x - side * 0.33, 10, 0, 0.06, 0.12, 17, accent)
		for _, z in { -7, 7 } do
			beam("Cable", x, 16, z, 0.09, 12, 0.09, steel)
			stripe(beam("Guide", x, 0.07, z, 0.12, 0.06, 3.6, accent))
		end
	end
end

-- Places where VehicleService stands cars. The top of each is the surface the wheels rest on.
local function addBays(garage: any, layout: any, site: any)
	local origin = garage:GetPivot()
	local bays = Kit.folder("Bays", garage)
	local envelope = layout.carSpawnEnvelope
	local size = Vector3.new(envelope[1], PAD_HEIGHT, envelope[3])
	local function add(name: string, frame: any)
		marker("Part", name, size, origin * frame * CFrame.new(0, -PAD_HEIGHT / 2, 0), bays)
	end
	local rigs = Kit.folder("InspectionRigs", garage)
	for index, pad in layout.carSpawns do
		inspectionRig(rigs, origin * facing(pad.position, pad.forward), index, pad.name)
		add(pad.name, facing(pad.position, pad.forward))
	end
	for index, at in OVERFLOW_PADS do
		local frame = facing({ at[1], 0, at[2] }, { 0, 0, -1 })
		local name = string.format("ANC_CarSpawn_Overflow_%02d", index)
		inspectionRig(rigs, origin * frame, #layout.carSpawns + index, name)
		add(name, frame)
		for _, side in { -1, 1 } do
			local line = Kit.block("PadLine", { 0, 0.4 }, { 0, 0.05 }, { 0, 19 }, ACCENT)
			line.CFrame = origin * frame * CFrame.new(side * 5, 0.04, 0)
			line.Anchored = true
			line.CanCollide = false
			line.CanQuery = false
			line.CanTouch = false
			line.CastShadow = false
			line.Parent = site
		end
	end
end

-- Ground around the building, so cars can reach the outer bay doors, and a fence around it.
local function addSite(garage: any, layout: any): any
	local origin = garage:GetPivot()
	local site: any = Instance.new("Model")
	site.Name = "Site"
	-- Always loaded, like the track, so a car never drives onto ground that is not there yet.
	site.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	site.Parent = garage

	local link = layout.anchors.TrackLink
	local front, gateHalf = link.position[3], link.size[1] / 2
	local function solid(name: string, x: Kit.Range, y: Kit.Range, z: Kit.Range, style: Kit.Style)
		local part = Kit.block(name, x, y, z, style)
		part.CFrame = origin * part.CFrame
		part.Anchored = true
		part.Parent = site
	end

	local half, back = SITE.halfWidth, SITE.back
	solid("Grass", { -half, half }, { -4, GRASS_TOP }, { front, back }, GRASS)
	local paved = SITE.pavedHalfWidth
	solid("Paving", { -paved, paved }, { -2, PAVED_TOP }, { front, SITE.pavedBack }, ASPHALT)

	local tall: Kit.Range = { -1, FENCE_HEIGHT }
	solid("Fence", { -half, half }, tall, { back - FENCE_WIDTH, back }, CONCRETE)
	for _, side in { -1, 1 } do
		local function across(from: number, to: number): Kit.Range
			return { math.min(side * from, side * to), math.max(side * from, side * to) }
		end
		solid("Fence", across(half - FENCE_WIDTH, half), tall, { front, back }, CONCRETE)
		-- From the gate's post to the corner, so the gate is the only way to the track.
		local frontRange = { front + 0.4, front + 0.4 + FENCE_WIDTH }
		solid("Fence", across(gateHalf + 4, half), tall, frontRange, CONCRETE)
	end
	return site
end

-- The detailed models from art/garage, on the props whose uploads are recorded.
local function addSkins(garage: any)
	local data = GarageSkins.load()
	local reports = GarageSkins.apply(garage, data)
	for _, room in data.placements.rooms do
		local report = reports[room.room]
		print(
			`Lobby skins, {room.room}: {#report.skinned} props, {report.scenery} other models,`
				.. ` {report.lights} lights, {report.surfaces} tiled parts, {report.facings} wall facings`
		)
		for _, line in report.keptParts do
			print(`  kept Parts on {line}`)
		end
	end
end

export type Options = { skins: boolean? }

local function build(options: Options?): any
	addPivotSupport()
	local layout = load("GarageLayout")
	local garage = load("GarageBlockout").build({
		name = "Garage",
		props = "detail",
		markers = false,
	})
	garage:SetAttribute("GarageSource", "Parts")
	if not options or options.skins ~= false then
		addSkins(garage)
		-- Continue the existing sealed workshop floor through the public aisle.
		for _, part in garage:GetDescendants() do
			if part.Name == "FLR_Lobby" or part.Name == "FLR_Concourse" then
				part.Material = Enum.Material.SmoothPlastic
				part.MaterialVariant = "GK_AeroFloor"
				part:SetAttribute("SkinVariant", "GK_AeroFloor")
				part.Color = roblox.Color3.new(1, 1, 1)
			end
		end
	end

	local link = CFrame.new(64, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	load("GarageAlign").alignToTrack(garage, link)

	addBays(garage, layout, addSite(garage, layout))
	addCounters(garage)
	local spawnAnchor = layout.anchors.PlayerSpawn
	local spawn = marker(
		"SpawnLocation",
		"Spawn",
		Vector3.new(10, 0.2, 10),
		garage:GetPivot()
			* facing(spawnAnchor.position, spawnAnchor.forward)
			* CFrame.new(0, 0.1, 0),
		garage
	)
	spawn.Neutral = true
	garage.Parent = nil
	return garage
end

return build
