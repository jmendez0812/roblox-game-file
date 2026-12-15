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
		props: string?        -- Stage 3 props: "proxy" (default: one box Part per prop, its
		                      --   world AABB), "detail" (Parts from GarageProps, one template
		                      --   per prop def cloned per instance) or "none"
		clearances: boolean?  -- show CLR_* clearance zones as see-through green boxes (default false)

	Stage 2+ assemblies become a Model per assembly (Parts + WedgeParts) inside
	their group folder; parts flagged approx are best-fit boxes of mitred/curved
	shapes (the imported .glb has the exact geometry).

	Stage 3 props become a Model per instance (PRP_<Room>_<Def>_NN) in their
	S3_* folder with attributes Prop, Room, Kind and (where set) Prompt / Slot /
	Door — Stage 4 hangs ProximityPrompts on the Prompt ones.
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
	props: string?,
	clearances: boolean?,
}

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function enumMaterial(name: string): Enum.Material
	local ok, m = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and m then m else Enum.Material.SmoothPlastic
end

local function applyMaterial(p: BasePart, slot: string)
	local mat = Layout.materials[slot]
	p.Material = enumMaterial(mat.material)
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
		p.Material = enumMaterial(mat.material)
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

	local propsMode = opts.props or "proxy"
	local layoutProps: { any } = (Layout :: any).props or {}
	if propsMode ~= "none" and #layoutProps > 0 then
		local templates: { [string]: Model } = {}
		local function template(defName: string): Model
			local t = templates[defName]
			if t then
				return t
			end
			local Props = require(script.Parent.GarageProps) :: any
			local def = Props.defs[defName]
			local m = Instance.new("Model")
			for _, pc in def.pieces do
				for i, q in pc.parts do
					local p: BasePart = if q[1] == "W" then Instance.new("WedgePart") else Instance.new("Part")
					p.Name = pc.suffix .. "_" .. tostring(i)
					p.Anchored = true
					p.Size = Vector3.new(q[5], q[6], q[7])
					local pos = Vector3.new(q[2], q[3], q[4])
					if q[8] ~= nil and typeof(q[8]) == "number" then
						p.CFrame = CFrame.fromMatrix(pos, Vector3.new(q[8], q[9], q[10]), Vector3.new(q[11], q[12], q[13]))
					else
						p.CFrame = CFrame.new(pos)
					end
					applyMaterial(p, pc.material)
					p.CanCollide = pc.collision ~= "None"
					p.CanTouch = p.CanCollide
					p.TopSurface = Enum.SurfaceType.Smooth
					p.BottomSurface = Enum.SurfaceType.Smooth
					p.Parent = m
				end
			end
			m.WorldPivot = CFrame.identity
			templates[defName] = m
			return m
		end
		for _, pr in layoutProps do
			local m: Model
			if propsMode == "detail" then
				m = template(pr.prop):Clone()
				m:PivotTo(origin * CFrame.new(v3(pr.pivot)) * CFrame.Angles(0, math.rad(pr.yaw), 0))
			else
				m = Instance.new("Model")
				local p = Instance.new("Part")
				p.Name = "Proxy"
				p.Anchored = true
				p.Size = v3(pr.size)
				p.CFrame = origin * CFrame.new(v3(pr.center))
				applyMaterial(p, pr.material)
				p.CanCollide = pr.collide
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
				p.Parent = m
				m.WorldPivot = origin * CFrame.new(v3(pr.pivot)) * CFrame.Angles(0, math.rad(pr.yaw), 0)
			end
			m.Name = pr.name
			m:SetAttribute("Prop", pr.prop)
			m:SetAttribute("Kind", pr.kind)
			m:SetAttribute("Room", pr.room)
			for _, key in { "prompt", "slot", "door", "reserve" } do
				if pr[key] ~= nil then
					m:SetAttribute(string.upper(string.sub(key, 1, 1)) .. string.sub(key, 2), pr[key])
				end
			end
			m.Parent = folder(pr.group)
		end
		for _, t in templates do
			t:Destroy()
		end
	end

	local zones: { any } = (Layout :: any).clearances or {}
	if opts.clearances and #zones > 0 then
		local f = folder("Clearances")
		for _, z in zones do
			local size = v3(z.size)
			local cf = origin * CFrame.new(v3(z.position) + Vector3.new(0, size.Y / 2, 0))
			local part = markerPart(z.name, cf, size, Color3.fromRGB(61, 220, 132), f)
			part.Transparency = 0.85
			part:SetAttribute("Use", z.use)
			part:SetAttribute("Room", z.room)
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
