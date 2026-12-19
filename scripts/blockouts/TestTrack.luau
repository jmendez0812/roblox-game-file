--[[
	The driving test area, outside the garage's east doors. A loop runs east along the straight,
	around the far turn, back over the hills and bumps, and around the near turn. Inside it is a
	pad with a slalom, tight turns and a ramp. Between the garage and the loop, off the driving
	line, is the recovery area where lost cars are put.

	- The ground is one flat slab level with the garage floor, so there are no seams to hit. Roads
	  and lines are drawn on top of it and cannot be hit.
	- X runs along the straight. The garage's outer wall is at x = 64, and its doors are around z = 0.
	- Cones are the only loose parts. The server stands them up again: see TestTrackService.
]]

local roblox = require("@lune/roblox")

local Kit = require("./ModelKit")

local CFrame, Color3, Enum, Instance, UDim2, Vector3 =
	roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance, roblox.UDim2, roblox.Vector3

local GARAGE_EDGE = 64
local GARAGE_HALF_DEPTH = 48
local NEAR_X = 200
local FAR_X = 1000
local TURN_RADIUS = 110
local ROAD_HALF_WIDTH = 20
local WALL_GAP = 6
local RETURN_Z = TURN_RADIUS * 2
local TURN_SEGMENTS = 24
local START_X = 120
local PAD = { x = { 270, 930 }, z = { 45, 175 } }
-- Three lanes joined by two hairpins, driven from the first lane's west end.
local TIGHT = { x = { 330, 470 }, lanes = { 102, 130, 158 }, radius = 14, halfWidth = 7 }
-- Spots in the recovery area, the first used first. Cars there face the straight.
local RECOVERY = { x = { 106, 86 }, z = { 0, -14, -28 } }

-- Drawn surfaces, from lowest to highest, so that they never flicker where they overlap.
local ROAD_TOP = 0.04
local LINE_TOP = 0.07

local GRASS: Kit.Style = { color = "#39452F", material = "Grass" }
local ASPHALT: Kit.Style = { color = "#5A5F66", material = "Asphalt" }
local PAD_SURFACE: Kit.Style = { color = "#50555C", material = "Concrete" }
local PAINT: Kit.Style = { color = "#E9EDF1" }
local RED: Kit.Style = { color = "#C8403A" }
local CONCRETE: Kit.Style = { color = "#8B9198", material = "Concrete" }
local DARK: Kit.Style = { color = "#1A1D21" }
local STEEL: Kit.Style = { color = "#4C525A", material = "Metal" }
local ORANGE: Kit.Style = { color = "#F26A21" }
local ACCENT: Kit.Style = { color = "#28B9DC", material = "Neon" }
local LAMP: Kit.Style = { color = "#F4F8FF", material = "Neon" }

local function around(middle: number, size: number): Kit.Range
	return { middle - size / 2, middle + size / 2 }
end

local function solid(parent: any, part: any): any
	part.Anchored = true
	part.Parent = parent
	return part
end

local function decor(parent: any, part: any): any
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- A flat marking whose top is at `top`.
local function paint(
	parent: any,
	name: string,
	x: Kit.Range,
	z: Kit.Range,
	top: number,
	style: Kit.Style
): any
	return decor(parent, Kit.block(name, x, { top - 0.05, top }, z, style))
end

-- A block `width` thick that joins two points on the ground.
local function between(
	name: string,
	from: { number },
	to: { number },
	width: number,
	y: Kit.Range,
	style: Kit.Style
): any
	local run = Vector3.new(to[1] - from[1], 0, to[2] - from[2])
	local part = Kit.block(name, { 0, run.Magnitude }, y, { 0, width }, style)
	part.CFrame = CFrame.new((from[1] + to[1]) / 2, (y[1] + y[2]) / 2, (from[2] + to[2]) / 2)
		* CFrame.Angles(0, math.atan2(-run.Z, run.X), 0)
	return part
end

local function addLabel(part: any, face: any, text: string)
	local gui: any = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.Parent = part

	local label: any = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.06, 0.1)
	label.Size = UDim2.fromScale(0.88, 0.8)
	label.Text = text
	label.TextColor3 = Color3.fromRGB(240, 244, 248)
	label.TextScaled = true
	label.FontFace = roblox.Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.Bold,
		Enum.FontStyle.Normal
	)
	label.Parent = gui
end

-- A sign beside the road. `towardX` is 1 when it is read while driving toward +X, or -1.
local function addSign(
	parent: any,
	text: string,
	x: number,
	z: number,
	towardX: number,
	style: Kit.Style
)
	decor(parent, Kit.block("SignPost", around(x, 0.3), { 0, 4 }, around(z, 0.3), STEEL))
	local board =
		decor(parent, Kit.block("SignBoard", around(x, 0.3), { 4, 7 }, around(z, 8), style))
	local face = if towardX > 0 then Enum.NormalId.Left else Enum.NormalId.Right
	addLabel(board, face, text)
end

-- Points along a half circle, from its low-Z end around to its high-Z end.
local function arcPoint(
	centerX: number,
	centerZ: number,
	side: number,
	radius: number,
	share: number
): { number }
	local angle = math.pi * share
	return { centerX + side * math.sin(angle) * radius, centerZ - math.cos(angle) * radius }
end

local function turnPoint(centerX: number, side: number, radius: number, share: number): { number }
	return arcPoint(centerX, TURN_RADIUS, side, radius, share)
end

local function addGround(parent: any)
	solid(
		parent,
		Kit.block(
			"Ground",
			{ GARAGE_EDGE, FAR_X + TURN_RADIUS + 70 },
			{ -4, 0 },
			{ -70, RETURN_Z + 70 },
			GRASS
		)
	)
end

local function addRoads(parent: any)
	local half = ROAD_HALF_WIDTH
	paint(
		parent,
		"Apron",
		{ GARAGE_EDGE, NEAR_X },
		{ -GARAGE_HALF_DEPTH, GARAGE_HALF_DEPTH },
		ROAD_TOP - 0.01,
		ASPHALT
	)
	paint(parent, "Pad", PAD.x, PAD.z, ROAD_TOP, PAD_SURFACE)
	for _, z in { 0, RETURN_Z } do
		paint(parent, "Road", { NEAR_X, FAR_X }, around(z, half * 2), ROAD_TOP, ASPHALT)
		for _, side in { -1, 1 } do
			paint(
				parent,
				"EdgeLine",
				{ NEAR_X, FAR_X },
				around(z + side * (half - 1), 0.4),
				LINE_TOP,
				PAINT
			)
		end
		for x = NEAR_X + 10, FAR_X - 10, 40 do
			paint(parent, "CenterLine", around(x, 12), around(z, 0.4), LINE_TOP, PAINT)
		end
	end

	for _, turn in { { x = FAR_X, side = 1 }, { x = NEAR_X, side = -1 } } do
		for index = 1, TURN_SEGMENTS do
			local from, to = (index - 1) / TURN_SEGMENTS, index / TURN_SEGMENTS
			-- Neighbors overlap at the inner edge, so they alternate in height.
			local top = ROAD_TOP - 0.02 - (index % 2) * 0.01
			local outer = (TURN_RADIUS + half) / TURN_RADIUS
			local a = turnPoint(turn.x, turn.side, TURN_RADIUS, from)
			local b = turnPoint(turn.x, turn.side, TURN_RADIUS, to)
			local road = between("Road", a, b, half * 2, { top - 0.05, top }, ASPHALT)
			road.Size = Vector3.new(road.Size.X * outer, road.Size.Y, road.Size.Z)
			decor(parent, road)
			for _, side in { -1, 1 } do
				local radius = TURN_RADIUS + side * (half - 1)
				decor(
					parent,
					between(
						"EdgeLine",
						turnPoint(turn.x, turn.side, radius, from),
						turnPoint(turn.x, turn.side, radius, to),
						0.4,
						{ LINE_TOP - 0.05, LINE_TOP },
						PAINT
					)
				)
			end
		end
	end
end

-- Distances along the straight, then a countdown to the turn.
local function addStraight(markings: any, signs: any)
	for row = 0, 1 do
		for column = 0, 9 do
			if (row + column) % 2 == 0 then
				paint(
					markings,
					"StartLine",
					{ START_X + row * 2, START_X + row * 2 + 2 },
					{ -20 + column * 4, -16 + column * 4 },
					LINE_TOP,
					PAINT
				)
			end
		end
	end
	addSign(signs, "START", START_X, -24, 1, DARK)
	for distance = 100, 500, 100 do
		local x = START_X + distance
		addSign(signs, tostring(distance), x, -23.5, 1, DARK)
		paint(markings, "DistanceLine", around(x, 0.6), { -19, 19 }, LINE_TOP, PAINT)
	end
	for _, distance in { 300, 200, 100 } do
		local x = FAR_X - distance
		addSign(signs, `BRAKE {distance}`, x, -23.5, 1, RED)
		paint(markings, "BrakeLine", around(x, 1.2), { -19, 19 }, LINE_TOP, RED)
	end
end

local function addBarriers(parent: any)
	local outer = TURN_RADIUS + ROAD_HALF_WIDTH + WALL_GAP
	local function wall(from: { number }, to: { number })
		solid(parent, between("Barrier", from, to, 1.6, { 0, 3 }, CONCRETE))
		decor(parent, between("BarrierGlow", from, to, 0.3, { 3, 3.15 }, ACCENT))
	end

	wall({ NEAR_X, TURN_RADIUS - outer }, { FAR_X, TURN_RADIUS - outer })
	wall({ NEAR_X, TURN_RADIUS + outer }, { FAR_X, TURN_RADIUS + outer })
	wall({ GARAGE_EDGE, -GARAGE_HALF_DEPTH }, { NEAR_X, TURN_RADIUS - outer })
	for index = 1, TURN_SEGMENTS do
		local from, to = (index - 1) / TURN_SEGMENTS, index / TURN_SEGMENTS
		wall(turnPoint(FAR_X, 1, outer, from), turnPoint(FAR_X, 1, outer, to))

		-- The near turn opens onto the garage, so its wall stops at the garage's corner.
		local a = turnPoint(NEAR_X, -1, outer, from)
		local b = turnPoint(NEAR_X, -1, outer, to)
		if a[2] > GARAGE_HALF_DEPTH then
			wall(a, b)
		elseif b[2] > GARAGE_HALF_DEPTH then
			wall({ GARAGE_EDGE, GARAGE_HALF_DEPTH }, b)
		end
	end
end

-- A smooth hill across the return straight: gentle at both ends and at the top.
local function addHill(parent: any, startX: number, length: number, height: number)
	local steps = 20
	local depth = 2
	local function heightAt(step: number): number
		return height * (1 - math.cos(2 * math.pi * step / steps)) / 2
	end
	for step = 1, steps do
		local x1, x2 = startX + length * (step - 1) / steps, startX + length * step / steps
		local y1, y2 = heightAt(step - 1), heightAt(step)
		local run = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		-- A little longer than the gap, so no cracks open between pieces at the crest.
		local part = Kit.block(
			"Hill",
			{ 0, run + 0.1 },
			{ 0, depth },
			{ 0, ROAD_HALF_WIDTH * 2 },
			ASPHALT
		)
		part.CFrame = CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, RETURN_Z)
			* CFrame.Angles(0, 0, math.atan2(y2 - y1, x2 - x1))
			* CFrame.new(0, -depth / 2, 0)
		solid(parent, part)
		if step % 2 == 0 then
			local line = Kit.block("CenterLine", { 0, run }, { 0, 0.05 }, { 0, 0.4 }, PAINT)
			line.CFrame = part.CFrame * CFrame.new(0, depth / 2 + 0.02, 0)
			decor(parent, line)
		end
	end
end

-- Low rounded ridges. The later ones alternate sides, to rock the car.
local function addBumps(parent: any, startX: number)
	local radius, height = 4, 0.3
	for index = 0, 9 do
		local isFull = index < 4
		local length = if isFull then ROAD_HALF_WIDTH * 2 - 4 else ROAD_HALF_WIDTH - 3
		local offset = if isFull then 0 else (index % 2 * 2 - 1) * (length / 2)
		local ridge = Kit.wheelCylinder("Bump", length, radius * 2, Vector3.zero, CONCRETE)
		ridge.CFrame = CFrame.new(startX + index * 14, height - radius, RETURN_Z + offset)
			* CFrame.Angles(0, math.pi / 2, 0)
		solid(parent, ridge)
	end
end

local function addRamp(parent: any, signs: any, x: number, z: number)
	local length, height, width = 28, 3, 16
	local ramp = Kit.part("WedgePart", "Ramp", { 0, width }, { 0, height }, { 0, length }, CONCRETE)
	-- A wedge rises toward its +Z end, which is turned to face +X.
	ramp.CFrame = CFrame.new(x, height / 2, z) * CFrame.Angles(0, math.pi / 2, 0)
	solid(parent, ramp)
	for _, side in { -1, 1 } do
		paint(
			parent,
			"RampLine",
			{ x - length / 2 - 40, x - length / 2 },
			around(z + side * width / 2, 0.5),
			LINE_TOP,
			PAINT
		)
	end
	addSign(signs, "RAMP", x - length / 2, z + width / 2 + 6, 1, DARK)
end

local function addTightTurns(markings: any, signs: any)
	local west, east = TIGHT.x[1], TIGHT.x[2]
	local half, radius = TIGHT.halfWidth, TIGHT.radius
	local surface = ROAD_TOP + 0.015
	for index, z in TIGHT.lanes do
		-- The first lane starts, and the last one ends, with a short run outside the hairpins.
		local from = if index == 1 then west - 40 else west
		local to = if index == #TIGHT.lanes then east + 30 else east
		paint(markings, "TightLane", { from, to }, around(z, half * 2), surface, ASPHALT)
		for _, side in { -1, 1 } do
			paint(
				markings,
				"TightLine",
				{ from, to },
				around(z + side * half, 0.4),
				LINE_TOP,
				PAINT
			)
		end
	end
	for _, turn in
		{
			{ x = east, z = (TIGHT.lanes[1] + TIGHT.lanes[2]) / 2, side = 1 },
			{ x = west, z = (TIGHT.lanes[2] + TIGHT.lanes[3]) / 2, side = -1 },
		}
	do
		local steps = 12
		local function at(distance: number, share: number): { number }
			return arcPoint(turn.x, turn.z, turn.side, distance, share)
		end
		for index = 1, steps do
			local from, to = (index - 1) / steps, index / steps
			local top = surface - 0.005 - (index % 2) * 0.005
			local road = between(
				"TightLane",
				at(radius, from),
				at(radius, to),
				half * 2,
				{ top - 0.05, top },
				ASPHALT
			)
			road.Size =
				Vector3.new(road.Size.X * (radius + half) / radius, road.Size.Y, road.Size.Z)
			decor(markings, road)
			-- The outside is striped red and white, so the corner can be seen coming.
			local stripe = if index % 2 == 0 then RED else PAINT
			for _, edge in { { radius - half, 0.4, PAINT }, { radius + half, 1.2, stripe } } do
				local distance, width, style = edge[1] :: number, edge[2] :: number, edge[3] :: any
				decor(
					markings,
					between(
						"TightLine",
						at(distance, from),
						at(distance, to),
						width,
						{ LINE_TOP - 0.05, LINE_TOP },
						style
					)
				)
			end
		end
	end
	addSign(signs, "TIGHT TURNS", west - 40, TIGHT.lanes[1] + half + 6, 1, DARK)
end

-- Marked spots where the server puts cars that left the world. Their height is the ground's.
local function addRecovery(track: any, markings: any, signs: any)
	local points = Kit.folder("ResetPoints", track)
	for _, x in RECOVERY.x do
		for _, z in RECOVERY.z do
			local point = Kit.block("ResetPoint", { 0, 1 }, { 0, 1 }, { 0, 1 }, DARK)
			point.Transparency = 1
			point.CFrame = CFrame.new(x, 0, z) * CFrame.Angles(0, -math.pi / 2, 0)
			decor(points, point)
			for _, side in { -1, 1 } do
				paint(
					markings,
					"RecoveryLine",
					around(x, 18),
					around(z + side * 5, 0.4),
					LINE_TOP,
					ACCENT
				)
			end
		end
	end
	addSign(signs, "RECOVERY AREA", RECOVERY.x[2] - 12, -14, -1, RED)
end

-- Invisible, named spots for the developer panel and the Studio tests, so neither repeats the track's
-- coordinates. Each sits on the ground and faces the way to drive.
local function addLocations(track: any)
	local locations = Kit.folder("Locations", track)
	local function add(id: string, label: string, at: { number }, toward: { number }, y: number?)
		local point = Kit.block(id, { 0, 1 }, { 0, 1 }, { 0, 1 }, DARK)
		point.Transparency = 1
		local from = Vector3.new(at[1], y or 0, at[2])
		point.CFrame = CFrame.lookAt(from, from + Vector3.new(toward[1], 0, toward[2]))
		point:SetAttribute("Label", label)
		point:SetAttribute("Order", #locations:GetChildren() + 1)
		decor(locations, point)
	end
	local east, west = { 1, 0 }, { -1, 0 }
	add("StartFinish", "Start / Finish", { START_X + 10, 0 }, east)
	add("BrakingZone", "Braking zone", { FAR_X - 300, 0 }, east)
	add("FarTurnEntry", "Far turn, entry", { FAR_X, 0 }, east)
	add("FarTurnMiddle", "Far turn, middle", turnPoint(FAR_X, 1, TURN_RADIUS, 0.5), { 0, 1 })
	add("Hills", "Hills, approach", { 930, RETURN_Z }, west)
	add("HillCrest", "Hills, on the crest", { 840, RETURN_Z }, west, 6)
	add("Bumps", "Bumps, approach", { 540, RETURN_Z }, west)
	add("NearTurnMiddle", "Near turn, middle", turnPoint(NEAR_X, -1, TURN_RADIUS, 0.5), { 0, -1 })
	add("Ramp", "Ramp, approach", { 540, 145 }, east)
	add("Slalom", "Slalom, start", { 315, 75 }, east)
	add("TightTurns", "Tight turns, start", { TIGHT.x[1] - 38, TIGHT.lanes[1] }, east)
	add("Hairpin", "Tight turns, hairpin", { TIGHT.x[2], TIGHT.lanes[1] }, east)
	add("BarrierEdge", "Beside the outer wall", { 500, -ROAD_HALF_WIDTH }, east)
	add("Recovery", "Recovery area", { RECOVERY.x[2], RECOVERY.z[3] }, east)
end

local function addCone(parent: any, index: number, x: number, z: number)
	local cone: any = Instance.new("Model")
	cone.Name = string.format("Cone%02d", index)
	local base = Kit.block("Base", around(x, 1.8), { 0, 0.2 }, around(z, 1.8), DARK)
	local pieces = { base }
	for layer, style in { ORANGE, PAINT, ORANGE } do
		local piece = Kit.wheelCylinder("Body", 0.8, 1.5 - layer * 0.35, Vector3.zero, style)
		piece.CFrame = CFrame.new(x, 0.2 + (layer - 0.5) * 0.8, z)
			* CFrame.Angles(0, 0, math.pi / 2)
		table.insert(pieces, piece)
	end
	for _, piece in pieces do
		piece.Anchored = false
		-- Wheels must not try to drive up onto a cone.
		piece.CanQuery = false
		piece.CustomPhysicalProperties = roblox.PhysicalProperties.new(0.2, 0.6, 0.2)
		piece.Parent = cone
		if piece ~= base then
			local weld: any = Instance.new("Weld")
			weld.Part0 = base
			weld.Part1 = piece
			weld.C0 = base.CFrame:Inverse() * piece.CFrame
			weld.Parent = piece
		end
	end
	cone.PrimaryPart = base
	cone.Parent = parent
end

local function addLamps(parent: any)
	local outer = TURN_RADIUS + ROAD_HALF_WIDTH + WALL_GAP + 3
	-- `inward` points from the pole to the road.
	local function pole(x: number, z: number, inward: { number })
		decor(parent, Kit.block("LampPost", around(x, 0.8), { 0, 26 }, around(z, 0.8), STEEL))
		local headX, headZ = x + inward[1] * 8, z + inward[2] * 8
		decor(parent, between("LampArm", { x, z }, { headX, headZ }, 0.5, { 25.5, 26 }, STEEL))
		local head = decor(
			parent,
			Kit.block("LampHead", around(headX, 3), { 25, 25.4 }, around(headZ, 3), LAMP)
		)
		local light: any = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 160
		light.Range = 60
		-- The game is lit by day: at 4 the lamps threw bright pools on the asphalt in sunshine.
		light.Brightness = 0.6
		light.Color = Color3.fromRGB(255, 244, 226)
		light.Shadows = false
		light.Parent = head
	end

	for x = NEAR_X - 50, FAR_X, 85 do
		pole(x, TURN_RADIUS - outer - (if x < NEAR_X then 10 else 0), { 0, 1 })
		if x > NEAR_X then
			pole(x, TURN_RADIUS + outer, { 0, -1 })
		end
	end
	for _, turn in { { x = FAR_X, side = 1 }, { x = NEAR_X, side = -1 } } do
		for step = 1, 4 do
			local at = turnPoint(turn.x, turn.side, outer, step / 5)
			if at[2] > GARAGE_HALF_DEPTH + 10 or turn.side > 0 then
				pole(at[1], at[2], { (turn.x - at[1]) / outer, (TURN_RADIUS - at[2]) / outer })
			end
		end
	end
	for x = PAD.x[1] + 60, PAD.x[2], 110 do
		pole(x, 110, { 0, -1 })
	end
end

local function build(): any
	local track: any = Instance.new("Model")
	track.Name = "TestTrack"
	-- Always loaded, so a fast car never outruns the ground.
	track.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local obstacles = Kit.folder("Obstacles", track)
	local signs = Kit.folder("Signs", track)
	local markings = Kit.folder("Markings", track)

	addGround(Kit.folder("Ground", track))
	addRoads(markings)
	addStraight(markings, signs)
	addBarriers(Kit.folder("Barriers", track))
	addHill(obstacles, 780, 120, 6)
	addHill(obstacles, 630, 120, 4)
	addSign(signs, "HILLS", 915, RETURN_Z + 23.5, -1, DARK)
	addBumps(obstacles, 380)
	addSign(signs, "BUMPS", 530, RETURN_Z + 23.5, -1, DARK)
	addRamp(obstacles, signs, 600, 145)
	addLamps(Kit.folder("Lamps", track))

	local cones = Kit.folder("Cones", track)
	for index = 1, 10 do
		addCone(cones, index, 300 + index * 48, 75)
	end
	addSign(signs, "SLALOM", 315, 60, 1, DARK)
	addTightTurns(markings, signs)
	addRecovery(track, markings, signs)
	addLocations(track)

	-- Where the lobby's gate joins the track: see GarageLobby. Its front is the way out of the garage.
	local link = Kit.block("GarageLink", { 0, 4 }, { 0, 1 }, { 0, 1 }, ACCENT)
	link.Transparency = 1
	link.CFrame = CFrame.new(GARAGE_EDGE, 0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	decor(track, link)

	return track
end

return build
