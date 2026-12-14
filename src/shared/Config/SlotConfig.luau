--[[
	Every customization slot in the order its tab appears, with the short label shown to
	players. A tab appears only when the vehicle offers the slot: see PartRules.isCustomizable.
]]

local Types = require("../Types")

local slots: { Types.SlotDefinition } = {
	{ slot = "Wheels", label = "Wheels" },
	{ slot = "FrontBumper", label = "Front" },
	{ slot = "RearBumper", label = "Rear" },
	{ slot = "SideSkirts", label = "Skirts" },
	{ slot = "Hood", label = "Hood" },
	{ slot = "Spoiler", label = "Spoiler" },
	{ slot = "Exhaust", label = "Exhaust" },
	{ slot = "Lighting", label = "Lights" },
	{ slot = "Accessories", label = "Extras" },
}

return slots
