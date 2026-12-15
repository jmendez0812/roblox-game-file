--[[
	Settings for private playtests. Review every one of them before the game is made public: see
	docs/PLAYTEST_GUIDE.md. Who may join is in src/server/PlaytestAllowlist.luau.
]]

local PlaytestConfig = {
	-- Lets every player use every vehicle. Turn this off for release, so that only owned ones count.
	unlockAllVehicles = true,
}

return PlaytestConfig
