local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Packs = require("../../scripts/TexturePacks")
local Test = require("../TestKit")
return {
	{
		name = "Rojo retains Studio's packed maps on garage materials, vehicles and parts",
		run = function()
			local ids = serde.decode("json", fs.readFile("art/texture-packs.json"))
			local place = roblox.deserializePlace(fs.readFile("build/AutomotiveShowdown.rbxl"))
			local count = 0
			for _, v in place:GetDescendants() do
				if v:IsA("SurfaceAppearance") or v:IsA("MaterialVariant") then
					local cached = ids[Packs.key(v)]
					Test.isTrue(
						cached ~= nil,
						"Save a Studio copy and run scripts/cache-textures for " .. v:GetFullName()
					)
					Test.equal((v :: any).TexturePack, cached, v:GetFullName())
					count += 1
				end
			end
			Test.isTrue(count > 0, "place has textured assets")
		end,
	},
	{
		name = "a changed map does not reuse a previous pack",
		run = function()
			local ids = serde.decode("json", fs.readFile("art/texture-packs.json"))
			for key, id in ids do
				local maps = string.split(key, "|")
				local v: any = roblox.Instance.new(maps[1] :: any)
				v.ColorMap = maps[2]
				v.NormalMap = maps[3]
				v.RoughnessMap = maps[4]
				v.MetalnessMap = maps[5]
				Packs.apply(v)
				Test.equal(v.TexturePack, id)
				v.NormalMap = "rbxassetid://1"
				Packs.apply(v)
				Test.equal(v.TexturePack, "")
			end
		end,
	},
}
