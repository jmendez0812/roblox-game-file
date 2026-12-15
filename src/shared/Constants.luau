--[[
	Values that are part of the code contract rather than game tuning.
	Anything a designer might adjust belongs in Config instead.
]]

return table.freeze({
	GAME_VERSION = "0.6.0",

	-- Increase when a remote's name, arguments or result shape changes. The client
	-- compares this against the server to detect mismatched code.
	PROTOCOL_VERSION = 5,

	REMOTES_FOLDER_NAME = "Remotes",

	-- Workspace folder holding every spawned vehicle.
	VEHICLES_FOLDER_NAME = "Vehicles",

	-- Attribute on a vehicle holding the UserId of whoever is driving it, or nil.
	DRIVER_ATTRIBUTE = "DriverUserId",

	-- True on a vehicle standing in its bay, from when it is brought out until it is driven.
	IN_BAY_ATTRIBUTE = "IsInBay",
})
