--!strict
--[[
	GarageBlockout — builds the current stage's blockout from GarageLayout as
	anchored Parts. Use it to test scale, walkability and track alignment in
	Studio BEFORE (or instead of) importing the Blender meshes.

	Studio command bar (Edit mode):
		local G = game.ReplicatedStorage.Garage
		local model = require(G.GarageBlockout).build()
		require(G.GarageAlign).alignToTrack(model, workspace.GarageLink)

	build(options?) options:
		parent: Instance?     -- default workspace
		origin: CFrame?       -- where the garage origin goes (default CFrame.identity)
		name: string?         -- default "GarageBlockout_Stage<N>"
		replace: boolean?     -- destroy an existing model with the same name (default true)
		markers: boolean?     -- add ANC_* anchor parts (default true)
		openings: boolean?    -- add OPN_* opening marker parts (default false)
		detail: boolean?      -- Stage 2+ assemblies from GarageDetail (default true)
		roof: boolean?        -- include the S2_Roof group (default true; false = see inside from above)
		skipGroups: { string }? -- extra group (folder) names to leave out, e.g. { "S2_Lights" }

	Stage 2+ assemblies become a Model per assembly (Parts + WedgeParts) inside
	their group folder; parts flagged approx are best-fit boxes of mitred/curved
	shapes (the imported .glb has the exact geometry).
]]

local Layout = require(script.Parent.GarageLayout)

local GarageBlockout = {}

export type Options = {
	parent: Instance?,
	origin: CFrame?,
	name: string?,
	replace: boolean?,
	markers: boolean?,
	openings: boolean?,
	detail: boolean?,
	roof: boolean?,
	skipGroups: { string }?,
}

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function applyMaterial(p: BasePart, slot: string)
	local mat = Layout.materials[slot]
	p.Material = (Enum.Material :: any)[mat.material]
	p.Color = rgb(mat.color)
	p.Transparency = mat.transparency or 0
end

local function markerPart(name: string, cf: CFrame, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.35
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

function GarageBlockout.build(options: Options?): Model
	local opts: Options = options or {}
	local parent: Instance = opts.parent or workspace
	local origin: CFrame = opts.origin or CFrame.identity
	local name = opts.name or ("GarageBlockout_Stage" .. tostring(Layout.stage))

	if opts.replace ~= false then
		local existing = parent:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end

	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("GarageStage", Layout.stage)

	local folders: { [string]: Folder } = {}
	local function folder(groupName: string): Folder
		local f = folders[groupName]
		if not f then
			f = Instance.new("Folder")
			f.Name = groupName
			f.Parent = model
			folders[groupName] = f
		end
		return f :: Folder
	end

	for _, b in Layout.blocks do
		local mat = Layout.materials[b.material]
		local p = Instance.new("Part")
		p.Name = b.name
		p.Anchored = true
		p.Size = v3(b.size)
		p.CFrame = origin * CFrame.new(v3(b.position))
		p.Material = (Enum.Material :: any)[mat.material]
		p.Color = rgb(mat.color)
		p.CanCollide = b.collide
		p.CastShadow = b.collide
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p:SetAttribute("Kind", b.kind)
		p:SetAttribute("MaterialSlot", b.material)
		if b.kind == "pivot" then
			p.Transparency = 1
			p.CanQuery = false
			p.CanTouch = false
		end
		p.Parent = folder(b.group)
	end

	if opts.detail ~= false then
		local Detail = require(script.Parent.GarageDetail)
		local skip: { [string]: boolean } = {}
		if opts.roof == false then
			skip.S2_Roof = true
		end
		for _, g in opts.skipGroups or {} do
			skip[g] = true
		end
		for _, a in Detail.assemblies do
			if skip[a.group] then
				continue
			end
			local m = Instance.new("Model")
			m.Name = a.name
			m:SetAttribute("Kind", a.kind)
			m:SetAttribute("MaterialSlot", a.material)
			for i, q in a.parts do
				local p: BasePart = if q[1] == "W" then Instance.new("WedgePart") else Instance.new("Part")
				p.Name = a.name .. "_" .. tostring(i)
				p.Anchored = true
				p.Size = Vector3.new(q[5], q[6], q[7])
				local pos = Vector3.new(q[2], q[3], q[4])
				if q[8] ~= nil and typeof(q[8]) == "number" then
					p.CFrame = origin * CFrame.fromMatrix(pos, Vector3.new(q[8], q[9], q[10]), Vector3.new(q[11], q[12], q[13]))
				else
					p.CFrame = origin * CFrame.new(pos)
				end
				applyMaterial(p, a.material)
				p.CanCollide = a.collide
				p.CanTouch = a.collide
				p.CastShadow = a.kind ~= "floor_marking" and a.kind ~= "light_diffuser"
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
				p.Parent = m
			end
			m.Parent = folder(a.group)
		end
	end

	if opts.markers ~= false then
		local anchors = folder("Anchors")
		for anchorName, a in Layout.anchors do
			local pos = v3(a.position)
			local cf = origin * CFrame.lookAt(pos, pos + v3(a.forward)) * CFrame.new(0, 0.25, 0)
			local part = markerPart("ANC_" .. anchorName, cf, Vector3.new(2, 0.5, 8), Color3.fromRGB(0, 255, 140), anchors)
			part:SetAttribute("Anchor", anchorName)
		end
	end

	if opts.openings then
		local openings = folder("Openings")
		for _, o in Layout.openings do
			local pos = v3(o.position) + Vector3.new(0, o.height / 2, 0)
			local cf = origin * CFrame.lookAt(pos, pos + v3(o.forward))
			local part = markerPart(o.name, cf, Vector3.new(o.width, o.height, 0.2), Color3.fromRGB(86, 204, 242), openings)
			part.Transparency = 0.8
			part:SetAttribute("Kind", o.kind)
			part:SetAttribute("Wall", o.wall)
		end
	end

	model.WorldPivot = origin
	model.Parent = parent
	return model
end

return GarageBlockout
