--!strict
--[[
	GarageSetup — one call that turns an imported garage .glb into a finished
	Roblox model: materials, glass, neon, collision, prop attributes.

	Roblox's 3D importer keeps object (node) names but drops the glTF extras
	(gk_material, gk_collision, gk_prompt ...). GarageMeshMap (generated) maps
	every exported name back to its material slot + CollisionFidelity, and
	GarageLayout.props carries every prop's metadata.

	Studio command bar, EDIT mode (CollisionFidelity can only be changed there):
		local G = game.ReplicatedStorage.Garage
		local garage = workspace.garage_stage4                 -- the imported model
		require(G.GarageAlign).setPivotFromRoot(garage)
		print(require(G.GarageSetup).apply(garage))           -- report table
		require(G.GarageSigns).build(garage)
		require(G.GaragePrompts).attach(garage)
		require(G.GarageLighting).apply(garage)
		require(G.GarageAlign).alignToTrack(garage, workspace.GarageLink)
	then save the place. (GarageRuntime.server.luau does the same at run time,
	minus CollisionFidelity.)

	apply(garage, options?) options:
		glassTransparency: number?  -- every M_Glass* slot (default 0.65)
		useProxies: boolean?        -- COL_* proxies collide, the detailed prop meshes
		                            --   don't (default true; false = per-piece collision)
		materialVariants: boolean?  -- set MeshPart.MaterialVariant = <slot name> when
		                            --   MaterialService has a MaterialVariant of that name
		                            --   (default true; see createMaterialVariants)
		fidelity: boolean?          -- try CollisionFidelity (default true; needs Edit mode)
		colors: boolean?            -- overwrite Color from the slot (default true)

	Rules per BasePart (looked up by its own name, then its parent's):
		material slot -> Material + Color (+ slot transparency); Roblox "Glass" slots ->
		glassTransparency; "Neon" slots -> CanCollide off, no shadow; collision
		"None" -> CanCollide/CanTouch off; COL_ proxies -> invisible, collide, no shadow,
		queryable (car wheels are raycasts); ROOT_Pivot -> hidden.
]]

local MaterialService = game:GetService("MaterialService")
local Layout = require(script.Parent.GarageLayout)
local Map = require(script.Parent.GarageMeshMap) :: any

local GarageSetup = {}

export type Options = {
	glassTransparency: number?,
	useProxies: boolean?,
	materialVariants: boolean?,
	fidelity: boolean?,
	colors: boolean?,
}

export type Report = {
	parts: number,
	matched: number,
	proxies: number,
	propModels: number,
	fidelitySet: number,
	fidelityFailed: number,
	variants: number,
	unmatched: { string },
}

local FIDELITY: { [string]: Enum.CollisionFidelity } = {
	Box = Enum.CollisionFidelity.Box,
	Hull = Enum.CollisionFidelity.Hull,
	Precise = Enum.CollisionFidelity.PreciseConvexDecomposition,
}

local ATTRS: { [string]: string } = {
	prompt = "Prompt",
	prompt_object = "PromptObject",
	slot = "Slot",
	door = "Door",
	reserve = "Reserve",
	host = "Host",
	hero = "Hero",
	note = "Note",
}
GarageSetup.PROP_ATTRIBUTES = ATTRS

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function enumMaterial(name: string): Enum.Material
	local ok, m = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and m then m else Enum.Material.SmoothPlastic
end

-- "<instance>_<suffix>" -> material slot, collision of that prop piece
local function pieceInfo(name: string): ({ string }?, string?)
	local inst, suffix = string.match(name, "^(.*)_([^_]+)$")
	if not inst or not suffix then
		return nil, nil
	end
	local def = Map.instances and Map.instances[inst]
	if not def then
		return nil, nil
	end
	local p = Map.pieces[def] and Map.pieces[def][suffix]
	return p, inst
end

-- Strip importer duplicates like "Name.001" / "Name (2)"
local function clean(name: string): string
	return (string.gsub(string.gsub(name, "%.%d%d%d$", ""), " %(%d+%)$", ""))
end

-- material slot, collision, kind ("mesh" | "piece" | "proxy"), instance name
function GarageSetup.lookup(part: Instance): (string?, string?, string?, string?)
	local names = { clean(part.Name) }
	if part.Parent then
		table.insert(names, clean(part.Parent.Name)) -- blockout: Model <assembly> / prop piece Parts
	end
	for _, n in names do
		local m = Map.meshes[n]
		if m then
			return m[1], m[2], "mesh", nil
		end
		local px = Map.proxies and Map.proxies[n]
		if px then
			return "M_Collision", px[2], "proxy", "PRP_" .. string.sub(n, 5)
		end
		local pc, inst = pieceInfo(n)
		if pc then
			return pc[1], pc[2], "piece", inst
		end
	end
	return nil, nil, nil, nil
end

function GarageSetup.applyMaterial(part: BasePart, slot: string, opts: Options?)
	local o: Options = opts or {}
	local mat = Layout.materials[slot]
	if not mat then
		return
	end
	part.Material = enumMaterial(mat.material)
	if o.colors ~= false then
		part.Color = rgb(mat.color)
	end
	if mat.material == "Glass" and string.sub(slot, 1, 7) == "M_Glass" then
		part.Transparency = o.glassTransparency or 0.65
	else
		part.Transparency = mat.transparency or 0
	end
	if mat.material == "Neon" then
		part.CanCollide = false
		part.CanTouch = false
		part.CastShadow = false
	end
	if o.materialVariants ~= false and MaterialService:FindFirstChild(slot) then
		part.MaterialVariant = slot
	end
	-- A tiling texture from the lobby build (scripts/blockouts/GarageSkins.luau). Only the concrete has a sealer tint.
	local skin = part:GetAttribute("SkinVariant")
	local variant = if typeof(skin) == "string"
		then MaterialService:FindFirstChild(skin, true)
		else nil
	if variant and variant:IsA("MaterialVariant") then
		-- The engine ignores a variant whose base material differs from the part.
		part.Material = variant.BaseMaterial
		part.MaterialVariant = variant.Name
		part.Color = if skin == "GK_AeroFloor" and variant.BaseMaterial == Enum.Material.Concrete
			then (if part.Name == "FLR_Lobby" then Color3.fromRGB(230,235,240) else Color3.fromRGB(211,215,219))
			else Color3.new(1, 1, 1)
	end
	if part:IsA("MeshPart") or part:IsA("Part") then
		part:SetAttribute("MaterialSlot", slot)
	end
end

local function setFidelity(part: BasePart, collision: string, report: Report)
	local f = FIDELITY[collision]
	if not f or not part:IsA("MeshPart") then
		return
	end
	local ok = pcall(function()
		(part :: MeshPart).CollisionFidelity = f
	end)
	if ok then
		report.fidelitySet += 1
	else
		report.fidelityFailed += 1
	end
end

function GarageSetup.apply(garage: Instance, options: Options?): Report
	local opts: Options = options or {}
	local report: Report = {
		parts = 0,
		matched = 0,
		proxies = 0,
		propModels = 0,
		fidelitySet = 0,
		fidelityFailed = 0,
		variants = 0,
		unmatched = {},
	}
	local useProxies = opts.useProxies ~= false

	-- which prop instances have a proxy in this model
	local hasProxy: { [string]: boolean } = {}
	if useProxies and Map.proxies then
		for name in Map.proxies do
			if garage:FindFirstChild(name, true) then
				hasProxy["PRP_" .. string.sub(name, 5)] = true
			end
		end
	end

	for _, d in garage:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local part = d :: BasePart
		report.parts += 1
		if part.Name == "ROOT_Pivot" then
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			continue
		end
		local slot, collision, kind, inst = GarageSetup.lookup(part)
		if not slot then
			if #report.unmatched < 50 then
				table.insert(report.unmatched, part:GetFullName())
			end
			continue
		end
		report.matched += 1
		if kind == "proxy" then
			report.proxies += 1
			part.Transparency = 1
			part.CastShadow = false
			part.CanQuery = true -- cars find the ground with raycasts
			part.CanTouch = true
			part.CanCollide = useProxies
			part:SetAttribute("CollisionProxy", inst)
			if opts.fidelity ~= false then
				setFidelity(part, collision or "Precise", report)
			end
			continue
		end
		GarageSetup.applyMaterial(part, slot :: string, opts)
		if part.MaterialVariant ~= "" then
			report.variants += 1
		end
		local collide = collision ~= "None" and Layout.materials[slot :: string].material ~= "Neon"
		if kind == "piece" and inst and hasProxy[inst] then
			collide = false -- the COL_ proxy collides for this prop
		end
		part.CanCollide = collide
		part.CanTouch = collide
		if string.sub(slot :: string, 1, 9) == "M_Light_E" or slot == "M_Collision" then
			part.CastShadow = false
		end
		if collide and opts.fidelity ~= false then
			setFidelity(part, collision :: string, report)
		end
	end

	-- prop attributes on the prop's Model / Empty (Prompt, PromptObject, Slot, Hero ...)
	for _, pr in (Layout :: any).props or {} do
		local obj = garage:FindFirstChild(pr.name, true)
		if not obj then
			continue
		end
		report.propModels += 1
		obj:SetAttribute("Prop", pr.prop)
		obj:SetAttribute("Kind", pr.kind)
		obj:SetAttribute("Room", pr.room)
		for key, attr in ATTRS do
			if pr[key] ~= nil then
				obj:SetAttribute(attr, pr[key])
			end
		end
	end
	if garage:IsA("Model") then
		garage:SetAttribute("GarageStage", Layout.stage)
	end
	return report
end

--[[
	Optional: create placeholder MaterialVariants named after the material slots
	(M_Concrete_Polished, M_Steel_Dark ...) in MaterialService, with the slot's
	base material. Add your ColorMap / NormalMap / RoughnessMap / MetalnessMap to
	them, then run apply() again: every part with that slot picks its variant up.
	A variant with no maps renders flat, so `slots` defaults to none: pass the
	slot names you are going to texture, e.g. { "M_Concrete_Polished" }.
]]
function GarageSetup.createMaterialVariants(slots: { string }): { MaterialVariant }
	local made = {}
	for _, slot in slots do
		local mat = Layout.materials[slot]
		if mat and not MaterialService:FindFirstChild(slot) then
			local v = Instance.new("MaterialVariant")
			v.Name = slot
			v.BaseMaterial = enumMaterial(mat.material)
			v.StudsPerTile = 8 -- matches the Blender UV density (UV_TILE = 8 studs)
			v.Parent = MaterialService
			table.insert(made, v)
		end
	end
	return made
end

return GarageSetup
