-- Read a local Studio save after its texture uploads have completed. No network calls.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Packs = require("./TexturePacks")
local source = assert(process.args[1], "Pass a Studio-saved .rbxl file")
local place = R.deserializePlace(fs.readFile(source))
local ids = {}
local count = 0
for _, item in place:GetDescendants() do
	if item:IsA("SurfaceAppearance") or item:IsA("MaterialVariant") then
		local key = Packs.key(item)
		local id = (item :: any).TexturePack
		if string.match(id, "^rbxassetid://%d+$") and not ids[key] then
			ids[key] = id
			count += 1
		end
	end
end
assert(count > 0, "Studio has not generated any texture packs")
local path = "art/texture-packs.json"
local cache = if fs.isFile(path) then serde.decode("json", fs.readFile(path)) else {}
for key, id in ids do
	cache[key] = id
end
fs.writeFile(path, serde.encode("json", cache, true) .. "\n")
print("Recorded", count, "texture packs")
