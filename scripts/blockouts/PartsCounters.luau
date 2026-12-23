-- Freestanding rolling tool chests beside the paths into each workshop.
local R = require("@lune/roblox")
local Kit = require("./ModelKit")
local Workshop = require("../../src/shared/Config/Workshop")
local CF, V, E = R.CFrame, R.Vector3, R.Enum

return function(garage: any)
	local folder = Kit.folder("PartsCounters", garage)
	local steel = "#48525C"
	local black = "#151D26"
	local chrome = "#A2AAB2"
	for id, station in Workshop.stations do
		local stand = Kit.folder(id, folder)
		local frame = garage:GetPivot() * CF.new(station.x, 0, station.z)
		local function piece(
			name: string,
			x: number,
			y: number,
			z: number,
			w: number,
			h: number,
			d: number,
			color: string,
			material: string?
		)
			local p: any = R.Instance.new("Part")
			p.Name = name
			p.Anchored = true
			p.CanCollide = name == "Cabinet"
			p.CanTouch = false
			p.CanQuery = p.CanCollide
			p.CastShadow = p.CanCollide
			p.Material = (E.Material :: any)[material or "Metal"]
			p.Color = R.Color3.fromHex(color)
			p.CFrame = frame * CF.new(x, y, z)
			p.Size = V.new(w, h, d)
			p.Parent = stand
			return p
		end
		piece("Cabinet", 0, 1.75, 0, 7, 2.6, 2.75, black)
		piece("Worktop", 0, 3.14, 0, 7.3, 0.18, 3, "#A5805B", "WoodPlanks")
		piece("Trim", 0, 2.97, -1.41, 7, 0.08, 0.1, station.color, "Neon")
		piece("KickPlate", 0, 0.5, -1.42, 6.95, 0.26, 0.1, steel, "DiamondPlate")
		for i = 1, 4 do
			local y = 0.84 + (i - 1) * 0.56
			piece("Drawer", -1, y, -1.4, 4.64, 0.515, 0.12, station.color)
			piece("Pull", -1, y + 0.15, -1.5, 4.3, 0.07, 0.09, chrome)
		end
		piece("Door", 2.37, 1.69, -1.4, 1.96, 2.2, 0.12, steel)
		piece("Latch", 1.75, 1.78, -1.5, 0.1, 1.2, 0.1, chrome)
		for _, side in { -1, 1 } do
			local x = side * 3.1
			for _, z in { -1, 1 } do
				local caster = piece("Caster", x, 0.31, z, 0.38, 0.6, 0.6, black, "Rubber")
				caster.Shape = E.PartType.Cylinder
				caster.CFrame *= CF.Angles(0, math.pi / 2, 0)
			end
			piece("Upright", x, 5, 1.2, 0.17, 3.6, 0.19, steel)
		end
		piece("Backplate", 0, 4.5, 1.24, 6.2, 2.5, 0.08, steel, "DiamondPlate")
		local header = piece("Header", 0, 6.29, 1.12, 6.6, 1.15, 0.4, black)
		local gui = R.Instance.new("SurfaceGui")
		gui.LightInfluence = 0
		gui.CanvasSize = R.Vector2.new(660, 115)
		gui.Parent = header
		local label = R.Instance.new("TextLabel")
		label.Text = string.upper(station.label)
		label.FontFace = R.Font.fromEnum(E.Font.GothamBold)
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = R.Color3.fromHex(station.color)
		label.Size = R.UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Parent = gui
		piece("Hood", 0, 5.7, 0.6, 6.7, 0.15, 1.6, black)
		local bar = piece("TaskLight", 0, 5.59, 0.12, 6.1, 0.08, 0.38, "#C0D1D8", "Neon")
		local lamp = R.Instance.new("SurfaceLight")
		lamp.Face = E.NormalId.Bottom
		lamp.Range = 8
		lamp.Angle = 105
		lamp.Brightness = 1.25
		lamp.Shadows = false
		lamp.Parent = bar
		for i = 0, 6 do
			local x = -2.5 + i * 0.46
			local h = 0.57 + i * 0.1
			piece("Wrench", x, 5.1 - h / 2, 1.08, 0.1, h, 0.1, chrome)
			local head = piece("Socket", x, 5.1, 1.08, 0.13, 0.29, 0.29, chrome)
			head.Shape = E.PartType.Cylinder
			head.CFrame *= CF.Angles(0, math.pi / 2, 0)
		end
		piece("Case", 1.76, 3.58, 0, 2.15, 0.7, 1.4, black, "SmoothPlastic")
		piece("Lid", 1.76, 3.96, 0, 2.22, 0.15, 1.44, station.color)
		for _, x in { 1.12, 2.4 } do
			piece("Clasp", x, 3.83, -0.74, 0.21, 0.27, 0.08, chrome)
		end
	end
end
