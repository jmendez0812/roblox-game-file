local roblox = require("@lune/roblox")

local GarageSkins = require("../../scripts/blockouts/GarageSkins")
local TestKit = require("../TestKit")

local CFrame, Instance, Vector3 = roblox.CFrame, roblox.Instance, roblox.Vector3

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

local function data(meshIds: any?): any
	return {
		placements = {
			room = "Aero",
			replaced = { "LGT_Aero" },
			props = { Shelf = { { asset = "Rack", at = { 1, 2, 0 }, yaw = 90 } } },
			scenery = {},
			lights = { { 10, 0, 20 } },
			lightSize = 6,
		},
		assets = { Rack = RACK },
		meshIds = meshIds or { Rack = { id = "rbxassetid://9", shape = "a" } },
		textureIds = IDS,
	}
end

-- A lobby with one Aero prop at `pivot`, built of a visible part and, if `proxy`, a collision proxy.
local function lobby(proxy: boolean): (any, any)
	local garage: any = Instance.new("Model")
	garage.WorldPivotData = CFrame.new()
	local prop: any = Instance.new("Model")
	prop.Name = "PRP_Aero_Shelf_01"
	prop.WorldPivotData = CFrame.new(50, 0, 0)
	prop:SetAttribute("Room", "Aero")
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
	light.Name = "LGT_Aero_Frame"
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
			local report = GarageSkins.apply(garage, data())
			TestKit.equal(#report.skinned, 1, "skinned")
			TestKit.equal(prop:FindFirstChild("Frame_1"), nil, "look removed")
			TestKit.isTrue(prop:FindFirstChild("COL_Proxy") ~= nil, "proxy kept")
			local mesh = garage.Skins.Skin_PRP_Aero_Shelf_01.Rack
			TestKit.isTrue(
				near(mesh.CFrame.Position, Vector3.new(50 + 1, 3, -2)),
				"placed on the prop"
			)
			TestKit.equal(mesh.CanCollide, false, "the mesh does not collide")
			TestKit.equal(mesh.SurfaceAppearance.MetalnessMap, "", "no metalness map")
			TestKit.equal(garage:FindFirstChild("LGT_Aero_Frame"), nil, "old light removed")
			TestKit.equal(#garage.SkinLights:GetChildren(), 1, "new light")
			TestKit.equal(garage:GetAttribute("ReplacedFixtures"), "LGT_Aero", "marked")

			local plain, other = lobby(false)
			GarageSkins.apply(plain, data())
			local blocker = other.SkinHitbox.Hitbox
			TestKit.equal(blocker.Transparency, 1, "a part that collides stays, unseen")
			TestKit.equal(blocker.CanCollide, true, "and still collides")
		end,
	},
	{
		name = "a prop keeps its Parts while a model is missing or changed after upload",
		run = function()
			for _, ids in { {}, { Rack = { id = "rbxassetid://9", shape = "old" } } } do
				local garage, prop = lobby(true)
				local report = GarageSkins.apply(garage, data(ids))
				TestKit.equal(#report.skinned, 0, "not skinned")
				TestKit.equal(#report.keptParts, 1, "reported")
				TestKit.isTrue(prop:FindFirstChild("Frame_1") ~= nil, "look kept")
			end
		end,
	},
}
