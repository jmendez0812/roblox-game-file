--[[
	Runtime smoke test of roblox/src/** against tests/luau/mock_roblox.luau.
	Run by tests/test_luau_runtime.py (it inlines the module sources). Globals
	provided by the harness: G (ModuleScript stand-ins by name), require, the mock
	Roblox API (Instance, Vector3, CFrame, game, workspace ...) and `mock`.
	Prints "PASS <name>" per check; any error fails the run.
]]

local Layout = require(G.GarageLayout)
local Map = require(G.GarageMeshMap)
local Props = require(G.GarageProps)

local function check(cond, msg)
	if not cond then
		error("FAIL: " .. msg, 2)
	end
end
local function count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end
local function near(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-4)
end

-------------------------------------------------------------------- data
check(Layout.stage >= 4, "Layout.stage >= 4")
local nSigns, nBack = #Layout.signs, 0
for _, s in Layout.signs do
	check(type(s.text) == "string" and #s.text > 0, "sign text " .. s.name)
	check(Map.meshes[s.face] ~= nil, "sign face mesh in map " .. s.face)
	if s.backText then
		nBack += 1
		check(s.backOffset and s.backOffset > 0, "backOffset " .. s.name)
	end
end
for _, pr in Layout.props do
	check(Map.instances[pr.name] == pr.prop, "instance map " .. pr.name)
end
for name, px in Map.proxies do
	check(Props.collision[px[1]] ~= nil, "proxy def has collision parts " .. name)
end
print("PASS data")

-------------------------------------------------------------------- blockout
local Blockout = require(G.GarageBlockout)
local model = Blockout.build({ props = "detail" })
check(model.Parent == workspace, "blockout parented")
local signFolder = model:FindFirstChild("SignText")
check(signFolder ~= nil, "SignText folder")
check(#signFolder:GetChildren() == nSigns + nBack, "one plate per sign face")
local plate = signFolder:GetChildren()[1]
local gui = plate:FindFirstChild("SignGui")
check(gui and gui.Face == "Enum.NormalId.Front" and gui.LightInfluence == 0, "SurfaceGui setup")
check(plate.CanCollide == false and plate.Transparency == 1, "plate invisible / no collide")
local proxies, visualsCollide = 0, 0
for _, pr in Layout.props do
	local m = model:FindFirstChild(pr.name, true)
	check(m ~= nil, "prop model " .. pr.name)
	local col = m:FindFirstChild("COL_Proxy")
	if col then
		proxies += 1
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p.CanCollide then
				visualsCollide += 1
			end
		end
	end
	if pr.prompt then
		check(m:GetAttribute("Prompt") == pr.prompt, "Prompt attribute " .. pr.name)
	end
	if pr.hero then
		check(m:GetAttribute("Hero") == "removable", "Hero attribute " .. pr.name)
	end
end
check(proxies == count(Map.proxies), "a COL_Proxy per proxied prop")
check(visualsCollide == 0, "proxied props: detailed parts don't collide")
print("PASS blockout (" .. #model:GetDescendants() .. " instances)")

-- sign plate orientation: plate front (LookVector) == sign normal, centre on the face
for _, s in Layout.signs do
	local p = signFolder:FindFirstChild(s.name)
	local lv = p.CFrame.LookVector
	check(
		near(lv.X, s.normal[1]) and near(lv.Y, s.normal[2]) and near(lv.Z, s.normal[3]),
		"plate faces normal " .. s.name
	)
	local up = p.CFrame.UpVector
	check(
		near(up.X, s.up[1]) and near(up.Y, s.up[2]) and near(up.Z, s.up[3]),
		"plate up " .. s.name
	)
	if s.backText then
		local b = signFolder:FindFirstChild(s.name .. "_Back")
		check(
			b ~= nil and near(b.CFrame.LookVector.Z, -s.normal[3]),
			"back plate faces away " .. s.name
		)
	end
end
print("PASS sign plates")

-------------------------------------------------------------------- prompts
local Prompts = require(G.GaragePrompts)
local pf = Prompts.attach(model)
local want = 0
for _, pr in Layout.props do
	if pr.prompt then
		want += 1
	end
end
check(#pf:GetChildren() == want, "one prompt per prompt prop")
local actions = {}
for _, a in pf:GetChildren() do
	local pp = a:FindFirstChild("GaragePrompt")
	check(pp and pp.ClassName == "ProximityPrompt" and #pp.ActionText > 0, "prompt object")
	actions[pp.ActionText] = true
	if pp.ActionText == "Customize Car" then
		check(
			pp.KeyboardKeyCode ~= "Enum.KeyCode.E",
			"Customize Car leaves E to the car's own prompt"
		)
	end
	local y = a.CFrame.Position.Y
	check(y >= 1 and y <= 5, "prompt anchor at reachable height " .. a.Name)
end
for _, need in
	{ "Run Dyno Pull", "Order Coffee", "Browse Rims", "Inspect Front Bumper", "Customize Car" }
do
	check(actions[need], "prompt action " .. need)
end
print("PASS prompts (" .. want .. ")")

-------------------------------------------------------------------- lighting
local Lighting = require(G.GarageLighting)
Lighting.apply(model)
local L = game:GetService("Lighting")
for _, n in { "GarageAtmosphere", "GarageBloom", "GarageColorCorrection", "GarageSunRays" } do
	check(L:FindFirstChild(n) ~= nil, "lighting effect " .. n)
end
local fx = model:FindFirstChild("FixtureLights")
check(fx and #fx:GetChildren() == #Layout.lights, "one SurfaceLight emitter per light point")
local sl = fx:GetChildren()[1]:FindFirstChild("SurfaceLight")
check(
	sl.Face == "Enum.NormalId.Bottom" and sl.Range <= 60 and sl.Shadows == false,
	"SurfaceLight setup"
)
local wash = model:FindFirstChild("WallWashLights")
check(wash and #wash:GetChildren() == 10, "ten wall-wash lights in the lobby")
for _, e in wash:GetChildren() do
	local pl = e:FindFirstChild("PointLight")
	check(pl and pl.Shadows == false and pl.Brightness > 0, "a soft wall-wash PointLight")
end
print("PASS lighting (" .. #Layout.lights .. " fixtures)")

-- A lobby with detailed models replaces each room's light bars with emitters under its hexagon
-- lights, in SkinLights/<Room>. Each room's new lights are as bright in total as its old ones.
local function countOf(prefix: string): number
	local n = 0
	for _, l in Layout.lights do
		if string.sub(l.assembly, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end
local nAero, nEngine = countOf("LGT_Aero"), countOf("LGT_Engine")
model:SetAttribute("ReplacedFixtures", "LGT_Aero,LGT_Engine")
local skinLights = Instance.new("Folder")
skinLights.Name = "SkinLights"
for room, count in { Aero = 4, Engine = 1 } do
	local roomFolder = Instance.new("Folder")
	roomFolder.Name = room
	for i = 1, count do
		local e = Instance.new("Part")
		e.Name = "SkinLight_0" .. i
		e.Size = Vector3.new(6, 0.05, 6)
		e.CFrame = model:GetPivot() * CFrame.new(100, 23, -10 * i)
		e.Parent = roomFolder
	end
	roomFolder.Parent = skinLights
end
skinLights.Parent = model
Lighting.addFixtures(model)
fx = model:FindFirstChild("FixtureLights")
check(nAero > 0 and nEngine > 0, "the layout has Aero and Engine lights")
check(
	#fx:GetChildren() == #Layout.lights - nAero - nEngine + 5,
	"both rooms' bars replaced by their new emitters"
)
local expected = {
	Aero = sl.Brightness * math.clamp(nAero / 4, 1, 3),
	Engine = sl.Brightness * math.clamp(nEngine / 1, 1, 3),
}
local seen = { Aero = 0, Engine = 0 }
for _, e in fx:GetChildren() do
	local fixture = e:GetAttribute("Fixture")
	check(string.sub(fixture, 1, 8) ~= "LGT_Aero", "no old Aero light")
	check(string.sub(fixture, 1, 10) ~= "LGT_Engine", "no old Engine light")
	local room = string.match(fixture, "^SkinLight_(%a+)_")
	if room then
		seen[room] += 1
		check(
			math.abs(e:FindFirstChild("SurfaceLight").Brightness - expected[room]) < 1e-6,
			room .. " lights as bright in total as before"
		)
	end
end
check(seen.Aero == 4 and seen.Engine == 1, "the new emitters, per room")
skinLights:Destroy()
model:SetAttribute("ReplacedFixtures", nil)
Lighting.addFixtures(model)
print("PASS lighting with replaced fixtures")

-------------------------------------------------------------------- vehicles
local V = require(G.GarageVehicles)
local pads = V.pads(model)
check(#pads == #Layout.carSpawns and #pads >= 8, "spawn pads")
for _, p in pads do
	check(near(p.cframe.Position.Y, p.deck), "pad on its deck " .. p.name)
	local route = V.exitRoute(model, p.name)
	check(#route >= 4, "exit route " .. p.name)
	local last = route[#route]
	local tl = Layout.anchors.TrackLink.position
	check(near(last.X, tl[1]) and near(last.Z, tl[3]), "route ends at TrackLink")
end
local car = Instance.new("Model")
car.Name = "TestCar"
local body = Instance.new("Part")
body.Parent = car
car.Parent = workspace
local cfCar = V.placeCar(model, car, pads[1].name)
check(near(cfCar.Position.Y, pads[1].deck + 2.55), "car box bottom on the deck")
local heroes = V.heroCars()
check(#heroes >= 6, "hero cars")
V.setHeroCar(model, heroes[1].name, false)
check(model:FindFirstChild(heroes[1].name, true) == nil, "hero hidden")
V.setHeroCar(model, heroes[1].name, true)
check(model:FindFirstChild(heroes[1].name, true) ~= nil, "hero restored")
print("PASS vehicles")

-------------------------------------------------------------------- imported .glb stand-in
local imp = Instance.new("Model")
imp.Name = "garage_stage4"
local root = Instance.new("MeshPart")
root.Name = "ROOT_Pivot"
root.CFrame = CFrame.new(-Layout.pivotOffset[1], -Layout.pivotOffset[2], -Layout.pivotOffset[3])
root.Parent = imp
local nMeshes = 0
for name in Map.meshes do
	local p = Instance.new("MeshPart")
	p.Name = name
	p.Parent = imp
	nMeshes += 1
end
for _, pr in Layout.props do
	local m = Instance.new("Model")
	m.Name = pr.name
	for suffix in Map.pieces[pr.prop] do
		local p = Instance.new("MeshPart")
		p.Name = pr.name .. "_" .. suffix
		p.Parent = m
	end
	m.Parent = imp
end
for name, px in Map.proxies do
	local p = Instance.new("MeshPart")
	p.Name = name
	p.Parent = imp:FindFirstChild("PRP_" .. string.sub(name, 5))
end
imp.Parent = workspace
require(G.GarageAlign).setPivotFromRoot(imp)
check(near(imp:GetPivot().Position.Magnitude, 0), "pivot recovered from ROOT_Pivot")
local Setup = require(G.GarageSetup)
local rep = Setup.apply(imp)
check(
	rep.matched == rep.parts - 1,
	"every imported part mapped (" .. rep.matched .. "/" .. rep.parts .. ")"
)
check(rep.proxies == count(Map.proxies), "proxies recognised")
check(rep.fidelityFailed == 0 and rep.fidelitySet > 0, "CollisionFidelity set (edit mode)")
for _, d in imp:GetDescendants() do
	if d:IsA("BasePart") then
		local slot = d:GetAttribute("MaterialSlot")
		local mat = slot and Layout.materials[slot]
		if mat and mat.material == "Glass" and string.sub(slot, 1, 7) == "M_Glass" then
			check(d.Transparency == 0.65, "glass transparency " .. d.Name)
		end
		if mat and mat.material == "Neon" then
			check(d.CanCollide == false, "neon no-collide " .. d.Name)
		end
		if d:GetAttribute("CollisionProxy") then
			check(d.Transparency == 1 and d.CanCollide, "proxy invisible + collides " .. d.Name)
			check(d.CanQuery, "wheels can find the proxy " .. d.Name)
		end
	end
end
for name in Map.proxies do
	local inst = imp:FindFirstChild("PRP_" .. string.sub(name, 5))
	for _, p in inst:GetChildren() do
		if p:IsA("BasePart") and not p:GetAttribute("CollisionProxy") then
			check(p.CanCollide == false, "proxied piece no-collide " .. p.Name)
		end
	end
end
local dyno = imp:FindFirstChild("PRP_Exhaust_DynoConsole_01")
check(dyno:GetAttribute("Prompt") == "Run Dyno Pull", "prop attributes on imported models")
-- run-time (no plugin capability): fidelity writes fail softly
mock.fidelityLocked = true
local rep2 = Setup.apply(imp)
check(rep2.fidelitySet == 0 and rep2.fidelityFailed > 0, "fidelity failures are caught")
mock.fidelityLocked = false
-- A floor the lobby build gave a tiling texture keeps it, untinted, through setup.
local floor = imp:FindFirstChild("FLR_Aero", true)
check(floor ~= nil, "the Aero floor is imported")
local materials = Instance.new("Folder")
materials.Name = "GarageMaterials"
local variant = Instance.new("MaterialVariant")
variant.BaseMaterial = Enum.Material.SmoothPlastic
variant.Name = "GK_AeroFloor"
variant.Parent = materials
materials.Parent = game:GetService("MaterialService")
floor:SetAttribute("SkinVariant", "GK_AeroFloor")
Setup.apply(imp)
check(floor.MaterialVariant == "GK_AeroFloor", "tiling texture kept")
check(floor.Material == variant.BaseMaterial, "tiling texture base material matches")
check(floor.Color == Color3.new(1, 1, 1), "tiling texture not tinted")
floor:SetAttribute("SkinVariant", "GK_Missing")
Setup.apply(imp)
check(floor.Color ~= Color3.new(1, 1, 1), "a missing texture keeps the plain look")
floor:SetAttribute("SkinVariant", nil)
materials:Destroy()
require(G.GarageSigns).build(imp)
check(
	#imp:FindFirstChild("SignText"):GetChildren() == nSigns + nBack,
	"signs on the imported model"
)
print("PASS imported model (" .. nMeshes .. " meshes, " .. rep.proxies .. " proxies)")

-------------------------------------------------------------------- align
local link = Instance.new("Part")
link.CFrame = CFrame.new(500, 10, -300) * CFrame.Angles(0, math.rad(90), 0)
link.Size = Vector3.new(4, 2, 4)
local pivot = require(G.GarageAlign).alignToTrack(imp, link)
local tl = require(G.GarageAlign).anchorWorldCFrame(imp, "TrackLink")
check(
	near(tl.Position.X, 500) and near(tl.Position.Y, 9) and near(tl.Position.Z, -300),
	"TrackLink lands on GarageLink"
)
check(pivot ~= nil, "align pivot")
print("PASS align")
