-- Cache Studio's generated TexturePack only for an exact material class and map set.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local path = "art/texture-packs.json"
local ids: { [string]: string } = if fs.isFile(path)
	then serde.decode("json", fs.readFile(path))
	else {}
local Packs = {}
function Packs.key(item: any): string
	return table.concat(
		{ item.ClassName, item.ColorMap, item.NormalMap, item.RoughnessMap, item.MetalnessMap },
		"|"
	)
end
function Packs.apply(item: any)
	item.TexturePack = ids[Packs.key(item)] or ""
end
return Packs
