--[[
	Values that are part of the code contract rather than game tuning.
	Anything a designer might adjust belongs in Config instead.
]]

return table.freeze({
	GAME_VERSION = "0.3.0",

	-- Increase when a remote's name, arguments or result shape changes. The client
	-- compares this against the server to detect mismatched code.
	PROTOCOL_VERSION = 3,

	REMOTES_FOLDER_NAME = "Remotes",

	-- Workspace folder holding every spawned vehicle.
	VEHICLES_FOLDER_NAME = "Vehicles",
})
