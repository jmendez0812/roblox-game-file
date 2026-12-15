--!strict
--[[
	GarageRuntime — server Script (Rojo: ServerScriptService.GarageServer.GarageRuntime).

	On server start it finds the garage in Workspace and wires it up:
	  1. imported .glb: pivot from ROOT_Pivot (GarageAlign.setPivotFromRoot)
	  2. GarageSetup.apply   materials / Glass 0.65 / Neon / CanCollide / proxies /
	                         prop attributes (CollisionFidelity is Edit-mode only:
	                         run GarageSetup.apply once from the command bar and save)
	  3. GarageSigns.build   SurfaceGui sign text (skipped if SignText already exists)
	  4. GaragePrompts       ProximityPrompts + server dispatch (GarageAction RemoteEvent)
	  5. GarageLighting      Lighting preset + fixture SurfaceLights

	Attributes on this Script (all optional):
	  GarageName (string)   exact name of the garage Model; default: the first Model with
	                        a GarageStage attribute, else the model holding ROOT_Pivot
	  Lighting (bool)       default true
	  LightingPreset (string) "showroom" | "night" (default "showroom")
	  HeroCars (bool)       default true; false parks every hero show car in ServerStorage
	  HideHeroCars (string) names of hero cars to park, separated by commas, so players can
	                        use what they stand on. GarageRuntime.meta.json frees the dyno.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local G = ReplicatedStorage:WaitForChild("Garage")

local GarageAlign = require(G:WaitForChild("GarageAlign")) :: any
local GarageSetup = require(G:WaitForChild("GarageSetup")) :: any
local GarageSigns = require(G:WaitForChild("GarageSigns")) :: any
local GaragePrompts = require(G:WaitForChild("GaragePrompts")) :: any
local GarageLighting = require(G:WaitForChild("GarageLighting")) :: any
local GarageVehicles = require(G:WaitForChild("GarageVehicles")) :: any

local function attr(name: string, default: any): any
	local v = script:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

local function topModel(inst: Instance): Model?
	local m: Model? = nil
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if cur:IsA("Model") then
			m = cur
		end
		cur = cur.Parent
	end
	return m
end

local function findGarage(): Model?
	local name: string = attr("GarageName", "")
	if name ~= "" then
		local m = workspace:FindFirstChild(name, true)
		return if m and m:IsA("Model") then m else nil
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("GarageStage") ~= nil then
			return d
		end
	end
	local root = workspace:FindFirstChild("ROOT_Pivot", true)
	return if root then topModel(root) else nil
end

local garage = findGarage()
if not garage then
	warn("[GarageRuntime] no garage model found in Workspace (set the GarageName attribute)")
	return
end

if garage:FindFirstChild("ROOT_Pivot", true) then
	GarageAlign.setPivotFromRoot(garage)
end
local report = GarageSetup.apply(garage, { fidelity = false })
if not garage:FindFirstChild("SignText") then
	GarageSigns.build(garage)
end
GaragePrompts.attach(garage)
GaragePrompts.listen(garage)
if attr("Lighting", true) then
	GarageLighting.apply(garage, { preset = attr("LightingPreset", "showroom") })
end
if attr("HeroCars", true) == false then
	GarageVehicles.setAllHeroCars(garage, false)
end
for name in string.gmatch(attr("HideHeroCars", ""), "[%w_]+") do
	GarageVehicles.setHeroCar(garage, name, false)
end
print(
	string.format(
		"[GarageRuntime] %s: %d/%d parts mapped, %d collision proxies, %d props tagged",
		garage.Name,
		report.matched,
		report.parts,
		report.proxies,
		report.propModels
	)
)
