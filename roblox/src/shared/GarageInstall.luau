--!strict
--[[
	GarageInstall — swaps the Part-built lobby in Workspace.Garage for an imported garage_stage4.glb.

	The game needs more than the building: car bays, a spawn point and the ground outside. This moves
	those over from the current Workspace.Garage, sets the meshes up and joins them to the track.

	Studio command bar, EDIT mode, with Rojo disconnected:
		require(game.ReplicatedStorage.Garage.GarageInstall).fromImport(workspace.garage_stage4)
	Then right-click Workspace.Garage > Save to File, and save over world/GarageLobby.rbxm.
]]

local GarageAlign = require(script.Parent.GarageAlign)
local GarageSetup = require(script.Parent.GarageSetup)
local GarageSigns = require(script.Parent.GarageSigns)

local GarageInstall = {}

-- What the game adds to the building: see scripts/blockouts/GarageLobby.luau.
local KEPT = { "Bays", "Site", "Spawn" }
-- Studs the imported building should measure, from docs/ROBLOX_IMPORT.md.
local EXPECTED_WIDTH, EXPECTED_DEPTH, TOLERANCE = 290, 281, 4

function GarageInstall.fromImport(imported: Model): Model
	local old = workspace:FindFirstChild("Garage")
	local track = workspace:FindFirstChild("TestTrack")
	local link = track and track:FindFirstChild("GarageLink")
	assert(old and old ~= imported, "Workspace.Garage must be the current lobby, not the import")
	assert(link and link:IsA("BasePart"), "Workspace.TestTrack.GarageLink is missing")
	for _, name in KEPT do
		assert(old:FindFirstChild(name), "Workspace.Garage has no " .. name)
	end

	GarageAlign.setPivotFromRoot(imported)
	local size = imported:GetExtentsSize()
	local wide, narrow = math.max(size.X, size.Z), math.min(size.X, size.Z)
	assert(
		math.abs(wide - EXPECTED_WIDTH) < TOLERANCE and math.abs(narrow - EXPECTED_DEPTH) < TOLERANCE,
		string.format("the import is %.0f x %.0f studs, not 290 x 281: check the importer's unit", wide, narrow)
	)
	for _, item in imported:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
		end
	end

	local report = GarageSetup.apply(imported)
	GarageAlign.alignToTrack(imported, link)
	GarageSigns.build(imported)
	for _, name in KEPT do
		(old:FindFirstChild(name) :: Instance).Parent = imported
	end
	imported:SetAttribute("GarageSource", "Mesh")
	old:Destroy()
	imported.Name = "Garage"
	imported.Parent = workspace

	print(
		string.format(
			"[GarageInstall] %d/%d parts mapped, %d proxies, %d not recognised",
			report.matched,
			report.parts,
			report.proxies,
			#report.unmatched
		)
	)
	return imported
end

return GarageInstall
