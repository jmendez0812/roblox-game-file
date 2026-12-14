--[[
	How each suspension preset changes a car's look. It never changes how a car drives.

	A vehicle offers the presets named in its `suspensionPresets`, in that order.
]]

local Types = require("../Types")

local presets: { [string]: Types.SuspensionDefinition } = {
	Stock = { displayName = "Factory", rideHeight = 0, camber = 0 },
	Lowered = { displayName = "Lowered", rideHeight = -0.15, camber = 1.5 },
	-- The Hoshi RS's lowest part is 0.36 studs off the ground, so going lower needs new parts.
	Slammed = { displayName = "Slammed", rideHeight = -0.28, camber = 5 },
	Lifted = { displayName = "Lifted", rideHeight = 0.5, camber = 0 },
}

return presets
