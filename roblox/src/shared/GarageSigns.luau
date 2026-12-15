--!strict
--[[
	GarageSigns — razor-sharp sign text for the Stage 4 sign boards.

	The .glb / blockout carries the sign GEOMETRY (dark steel frame SGN_*_Frame,
	dark face panel SGN_*_Face, Neon LED edge SGN_*_Glow, Neon arrow plates
	SGN_*_Arrow). The TEXT is a SurfaceGui, so it stays crisp at any distance
	and can be edited/translated without re-exporting meshes. For every entry in
	GarageLayout.signs this module adds one invisible, non-colliding plate just in
	front of the face panel with a SurfaceGui (PixelsPerStud sizing, unaffected by
	lighting) on its Front face. Double-sided hanging boards get a second plate
	for `backText`.

	Command bar (Edit mode) or a server Script:
		local G = game.ReplicatedStorage.Garage
		local garage = workspace.GarageBlockout_Stage4           -- or the imported model
		require(G.GarageSigns).build(garage)                      -- garage pivot = garage origin

	build(garage, options?) options:
		pixelsPerStud: number?  -- text resolution (default 40; 60+ for close-up screenshots)
		brightness: number?     -- SurfaceGui.Brightness (default 1.5, > 1 = glows with Bloom)
		maxDistance: number?    -- hide text beyond this many studs (default 350)
		kinds: { string }?      -- only these sign kinds (wing_title, wing_door, lobby_back,
		                        --   section, hanging, zone, facade, spawn_pad)
		font: Font?             -- default Gotham Black (titles) / Gotham Bold (others)
		folderName: string?     -- default "SignText"
	Returns the Folder (re-running replaces it).
]]

local Layout = require(script.Parent.GarageLayout)

local GarageSigns = {}

export type Options = {
	pixelsPerStud: number?,
	brightness: number?,
	maxDistance: number?,
	kinds: { string }?,
	font: Font?,
	folderName: string?,
}

local TITLE_KINDS = { wing_title = true, facade = true, hanging = true, zone = true }
local PLATE_OFFSET = 0.03 -- studs in front of the face panel (no z-fighting, no visible gap)

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, font: Font, color: Color3, stroke: Color3)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Text = text
	l.TextScaled = true -- needs wrapping: Roblox turns scaling off when TextWrapped is false
	l.TextWrapped = true
	l.FontFace = font
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	local s = Instance.new("UIStroke")
	s.Color = stroke
	s.Thickness = 1.5
	s.Transparency = 0.35
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = l
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 300
	c.Parent = l
	l.Parent = parent
	return l
end

-- One plate + SurfaceGui. `cf` = plate centre, LookVector = direction the text faces.
local function plate(
	parent: Instance,
	name: string,
	cf: CFrame,
	w: number,
	h: number,
	text: string,
	sub: string?,
	arrow: string?,
	sign: any,
	opts: Options
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(w, h, 0.05)
	p.CFrame = cf
	p:SetAttribute("SignKind", sign.kind)
	p:SetAttribute("SignText", text)

	local ppS = opts.pixelsPerStud or 40
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = ppS
	gui.LightInfluence = 0
	gui.Brightness = opts.brightness or 1.5
	gui.MaxDistance = opts.maxDistance or 350
	gui.ClipsDescendants = true
	gui.Adornee = p

	local accent = rgb(sign.accentColor)
	local isTitle = TITLE_KINDS[sign.kind] == true
	local font = opts.font
		or Font.fromEnum(if isTitle then Enum.Font.GothamBlack else Enum.Font.GothamBold)
	local textColor = if sign.kind == "spawn_pad" then accent else Color3.fromRGB(245, 247, 250)

	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = gui
	local pad = Instance.new("UIPadding")
	local edge = UDim.new(0, math.floor(math.min(w, h) * 0.08 * ppS))
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = edge, edge, edge, edge
	-- the Neon arrow plate (geometry) sits inside the text area: keep the text off it
	local arrowRoom = UDim.new(0, math.floor((h + 0.2) * ppS))
	if arrow == "left" or arrow == "up" then
		pad.PaddingLeft = arrowRoom
	elseif arrow == "right" then
		pad.PaddingRight = arrowRoom
	end
	pad.Parent = frame

	if sub and sub ~= "" then
		label(frame, text, UDim2.fromScale(1, 0.66), UDim2.fromScale(0, 0), font, textColor, accent)
		label(frame, sub, UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7), Font.fromEnum(Enum.Font.GothamMedium), accent, accent)
	else
		label(frame, text, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), font, textColor, accent)
	end
	gui.Parent = p
	p.Parent = parent
	return p
end

function GarageSigns.build(garage: Model, options: Options?): Folder
	local opts: Options = options or {}
	local signs: { any } = (Layout :: any).signs or {}
	local folderName = opts.folderName or "SignText"
	local old = garage:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName

	local only: { [string]: boolean }? = nil
	if opts.kinds then
		local set: { [string]: boolean } = {}
		for _, k in opts.kinds do
			set[k] = true
		end
		only = set
	end

	local origin = garage:GetPivot()
	for _, sg in signs do
		if only and not only[sg.kind] then
			continue
		end
		local c, n, up = v3(sg.center), v3(sg.normal), v3(sg.up)
		local w, h = sg.size[1], sg.size[2]
		local pos = c + n * PLATE_OFFSET
		plate(folder, sg.name, origin * CFrame.lookAt(pos, pos + n, up), w, h, sg.text, sg.sub, sg.arrow, sg, opts)
		if sg.backText then
			-- back face of a double-sided board: backOffset = board depth between the faces
			local depth: number = sg.backOffset or 0.82
			local bpos = c - n * (depth + PLATE_OFFSET)
			plate(folder, sg.name .. "_Back", origin * CFrame.lookAt(bpos, bpos - n, up), w, h, sg.backText, nil, sg.backArrow, sg, opts)
		end
	end
	folder.Parent = garage
	return folder
end

return GarageSigns
