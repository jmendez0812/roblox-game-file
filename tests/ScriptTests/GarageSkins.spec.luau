local roblox = require("@lune/roblox")

local GarageSkins = require("../../scripts/blockouts/GarageSkins")
local TestKit = require("../TestKit")

local CFrame, Instance, Vector3 = roblox.CFrame, roblox.Instance, roblox.Vector3
local LOW, HIGH = Vector3.new(0, 0, -50), Vector3.new(50, 28, 0)

-- 4 wide, 2 deep and 6 high in Blender, standing on its origin.
local RACK = { low = { -2, -1, 0 }, high = { 2, 1, 6 }, shape = "a", set = "Workshop" }
local IDS = {
	Workshop_ColorMap = "rbxassetid://1",
	Workshop_NormalMap = "rbxassetid://2",
	Workshop_RoughnessMap = "rbxassetid://3",
	Workshop_MetalnessMap = "",
}

local function near(a: any, b: any): boolean
	return (a - b).Magnitude < 1e-4
end

-- One room's placements: a shelf skinned with the rack, and one light replacing the room's bars.
local function roomOf(room: string): any
	return {
		room = room,
		replaced = { "LGT_" .. room },
		props = { Shelf = { { asset = "Rack", at = { 1, 2, 0 }, yaw = 90 } } },
		scenery = {},
		lights = { { 10, 0, 20 } },
		lightSize = 6,
	}
end

local function data(meshIds: any?, rooms: { any }?): any
	return {
		placements = { rooms = rooms or { roomOf("Aero") } },
		assets = { Rack = RACK },
		meshIds = meshIds or { Rack = { id = "rbxassetid://9", shape = "a" } },
		textureIds = IDS,
	}
end

-- A lobby with one prop of `room` (Aero by default) at x 50, built of a visible part and, if `proxy`,
-- a collision proxy.
local function lobby(proxy: boolean, room: string?, garage: any?): (any, any)
	room = room or "Aero"
	if not garage then
		garage = Instance.new("Model")
		garage.WorldPivotData = CFrame.new()
	end
	local prop: any = Instance.new("Model")
	prop.Name = `PRP_{room}_Shelf_01`
	prop.WorldPivotData = CFrame.new(50, 0, 0)
	prop:SetAttribute("Room", room)
	prop:SetAttribute("Prop", "Shelf")
	local look: any = Instance.new("Part")
	look.Name = "Frame_1"
	look.CanCollide = true
	look.Parent = prop
	if proxy then
		local col: any = Instance.new("Model")
		col.Name = "COL_Proxy"
		Instance.new("Part").Parent = col
		col.Parent = prop
	end
	prop.Parent = garage
	local light: any = Instance.new("Model")
	light.Name = `LGT_{room}_Frame`
	light.Parent = garage
	return garage, prop
end

return {
	{
		name = "a model is placed as Blender placed it, in Roblox's axes",
		run = function()
			TestKit.isTrue(near(GarageSkins.toRoblox({ 1, 2, 3 }), Vector3.new(1, 3, -2)), "axes")
			local frame, size =
				GarageSkins.frameOf({ asset = "Rack", at = { 0, 0, 0 } }, RACK, CFrame.new())
			TestKit.isTrue(near(size, Vector3.new(4, 6, 2)), "size")
			TestKit.isTrue(near(frame.Position, Vector3.new(0, 3, 0)), "stands on the floor")
			-- Turned 90 degrees, Blender's +X points along Blender's +Y, which is Roblox's -Z.
			local turned = GarageSkins.frameOf(
				{ asset = "Rack", at = { 0, 0, 0 }, yaw = 90 },
				RACK,
				CFrame.new()
			)
			local unturned = turned * CFrame.Angles(0, math.pi, 0)
			TestKit.isTrue(near(unturned.RightVector, Vector3.new(0, 0, -1)), "yaw")
			local small = select(
				2,
				GarageSkins.frameOf(
					{ asset = "Rack", at = { 0, 0, 0 }, scale = 0.5 },
					RACK,
					CFrame.new()
				)
			)
			TestKit.isTrue(near(small, Vector3.new(2, 3, 1)), "scale")
		end,
	},
	{
		name = "a skinned prop loses its look, keeps its collision, and the new lights replace the old",
		run = function()
			local garage, prop = lobby(true)
			local report = GarageSkins.apply(garage, data()).Aero
			TestKit.equal(#report.skinned, 1, "skinned")
			TestKit.equal(prop:FindFirstChild("Frame_1"), nil, "look removed")
			TestKit.isTrue(prop:FindFirstChild("COL_Proxy") ~= nil, "proxy kept")
			local mesh = garage.Skins.Aero.Skin_PRP_Aero_Shelf_01.Rack
			TestKit.isTrue(
				near(mesh.CFrame.Position, Vector3.new(50 + 1, 3, -2)),
				"placed on the prop"
			)
			TestKit.equal(mesh.CanCollide, false, "the mesh does not collide")
			TestKit.equal(mesh.SurfaceAppearance.MetalnessMap, "", "no metalness map")
			TestKit.equal(garage:FindFirstChild("LGT_Aero_Frame"), nil, "old light removed")
			TestKit.equal(#garage.SkinLights.Aero:GetChildren(), 1, "new light")
			TestKit.equal(garage:GetAttribute("ReplacedFixtures"), "LGT_Aero", "marked")

			local plain, other = lobby(false)
			GarageSkins.apply(plain, data())
			local blocker = other.SkinHitbox.Hitbox
			TestKit.equal(blocker.Transparency, 1, "a part that collides stays, unseen")
			TestKit.equal(blocker.CanCollide, true, "and still collides")
		end,
	},
	{
		name = "a model casts a shadow unless its placement turns shadows off",
		run = function()
			local room = roomOf("Aero")
			local garage = lobby(true)
			GarageSkins.apply(garage, data(nil, { room }))
			TestKit.equal(garage.Skins.Aero.Skin_PRP_Aero_Shelf_01.Rack.CastShadow, true, "default")
			room.props.Shelf[1].shadow = false
			local unshaded = lobby(true)
			GarageSkins.apply(unshaded, data(nil, { room }))
			TestKit.equal(
				unshaded.Skins.Aero.Skin_PRP_Aero_Shelf_01.Rack.CastShadow,
				false,
				"turned off"
			)
		end,
	},
	{
		name = "a prop keeps its Parts while a model is missing or changed after upload",
		run = function()
			for _, ids in { {}, { Rack = { id = "rbxassetid://9", shape = "old" } } } do
				local garage, prop = lobby(true)
				local report = GarageSkins.apply(garage, data(ids)).Aero
				TestKit.equal(#report.skinned, 0, "not skinned")
				TestKit.equal(#report.keptParts, 1, "reported")
				TestKit.isTrue(prop:FindFirstChild("Frame_1") ~= nil, "look kept")
			end
		end,
	},
	{
		name = "a wall facing covers only the room's side and stops at its edges",
		run = function()
			-- A wall along X at z = 1, 2 thick, running past the room at both ends: its face is z = 0.
			local frame, size =
				GarageSkins.facing(CFrame.new(25, 14, 1), Vector3.new(80, 28, 2), LOW, HIGH)
			TestKit.isTrue(near(size, Vector3.new(50, 28, 0.04)), "clipped to the room")
			TestKit.isTrue(
				near(frame.Position, Vector3.new(25, 14, -0.04)),
				"just off the wall, inside"
			)
			-- A wall along Z on the room's far side faces the other way.
			local side, sideSize =
				GarageSkins.facing(CFrame.new(51, 10, -25), Vector3.new(2, 20, 10), LOW, HIGH)
			TestKit.isTrue(near(sideSize, Vector3.new(0.04, 20, 10)), "side wall")
			TestKit.isTrue(near(side.Position, Vector3.new(49.96, 10, -25)), "faces the room")
			TestKit.equal(
				GarageSkins.facing(CFrame.new(25, 14, 30), Vector3.new(80, 28, 2), LOW, HIGH),
				nil,
				"a wall elsewhere"
			)
			TestKit.equal(
				GarageSkins.facing(CFrame.new(90, 14, 1), Vector3.new(20, 28, 2), LOW, HIGH),
				nil,
				"a piece past the room"
			)
		end,
	},
	{
		name = "tiling materials need every map, and only then do the floor and walls change",
		run = function()
			local function withTiles(ids: any): any
				local d = data()
				local aero = d.placements.rooms[1]
				aero.surfaces = { FLR_Aero = "Workshop" }
				aero.walls = {
					tile = "Workshop",
					names = { "WAL_A" },
					low = { 0, 0, 0 },
					high = { 50, 50, 28 },
				}
				aero.tile = 16
				d.textureIds = ids
				return d
			end
			local folder = GarageSkins.materials(withTiles(IDS))
			local variant = folder:FindFirstChild("GK_Workshop")
			TestKit.isTrue(
				variant ~= nil and variant.ClassName == "MaterialVariant",
				"variant made"
			)
			TestKit.equal(variant.StudsPerTile, 16, "tile size")
			TestKit.equal(variant.ColorMap, "rbxassetid://1", "color map")
			TestKit.equal(GarageSkins.materials(withTiles({})), nil, "no variant without its maps")
			TestKit.equal(GarageSkins.materials(data()), nil, "no variant without tiles")

			for _, ids in { IDS, {} } do
				local garage = lobby(true)
				local floor: any = Instance.new("Part")
				floor.Name = "FLR_Aero"
				floor.Parent = garage
				local wall: any = Instance.new("Part")
				wall.Name = "WAL_A_P01"
				wall.Size = Vector3.new(80, 28, 2)
				wall.CFrame = CFrame.new(25, 14, 1)
				wall.Parent = garage
				local report = GarageSkins.apply(garage, withTiles(ids)).Aero
				local ready = ids == IDS
				TestKit.equal(report.surfaces, if ready then 1 else 0, "floor")
				TestKit.equal(report.facings, if ready then 1 else 0, "wall")
				TestKit.equal(
					floor:GetAttribute("SkinVariant"),
					if ready then "GK_Workshop" else nil,
					"marked"
				)
			end
		end,
	},
	{
		name = "two rooms skin their own props",
		run = function()
			local garage, aero = lobby(true)
			local _, engine = lobby(true, "Engine", garage)
			local ids = { Rack = { id = "rbxassetid://9", shape = "a" } }
			local engineRoom = roomOf("Engine")
			engineRoom.props = { Shelf = { { asset = "Bench", at = { 0, 0, 0 } } } }
			local reports = GarageSkins.apply(garage, data(ids, { roomOf("Aero"), engineRoom }))
			TestKit.equal(#reports.Aero.skinned, 1, "Aero skinned")
			TestKit.equal(#reports.Engine.keptParts, 1, "Engine keeps its Parts: no Bench id")
			TestKit.equal(aero:FindFirstChild("Frame_1"), nil, "Aero's look replaced")
			TestKit.isTrue(engine:FindFirstChild("Frame_1") ~= nil, "Engine's look kept")
			TestKit.isTrue(
				garage.Skins.Aero:FindFirstChild("Skin_PRP_Aero_Shelf_01") ~= nil,
				"folder"
			)
		end,
	},
	{
		name = "a wall between two rooms gets one facing on each side",
		run = function()
			local garage: any = Instance.new("Model")
			garage.WorldPivotData = CFrame.new()
			local wall: any = Instance.new("Part")
			wall.Name = "WAL_A_B_P01"
			wall.Size = Vector3.new(50, 28, 2)
			wall.CFrame = CFrame.new(25, 14, 0)
			wall.Parent = garage
			-- Blender's y is Roblox's -z: room A is at Roblox z < 0, room B at z > 0.
			local function walled(room: string, low: { number }, high: { number }): any
				local r = roomOf(room)
				r.lights = {}
				r.walls = { tile = "Workshop", names = { "WAL_A_B" }, low = low, high = high }
				return r
			end
			local reports = GarageSkins.apply(
				garage,
				data(nil, {
					walled("A", { 0, 1, 0 }, { 50, 40, 28 }),
					walled("B", { 0, -40, 0 }, { 50, -1, 28 }),
				})
			)
			TestKit.equal(reports.A.facings, 1, "one on A's side")
			TestKit.equal(reports.B.facings, 1, "one on B's side")
			local a = garage.Skins.A.WallFacings.WallFacing.CFrame.Position.Z
			local b = garage.Skins.B.WallFacings.WallFacing.CFrame.Position.Z
			TestKit.isTrue(a < -1 and b > 1, `sides: A at z {a}, B at z {b}`)
		end,
	},
	{
		name = "an old placements file is refused",
		run = function()
			local old = data()
			old.placements = roomOf("Aero")
			local ok, problem = pcall(GarageSkins.apply, lobby(true), old)
			TestKit.equal(ok, false, "refused")
			TestKit.isTrue(
				string.find(tostring(problem), "placements.json is from an older build", 1, true)
					~= nil,
				tostring(problem)
			)
		end,
	},
}
