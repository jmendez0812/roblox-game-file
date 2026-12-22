--[[
	Every sound the lobby can play, by cue name. A cue with an empty `assetId` is silent: the code
	that plays it is in place, the sound itself is not made yet. See assets/Audio/README.md for what
	each one should sound like.

	`group` names a SoundGroup the volume settings will control.
]]

export type Cue = { assetId: string, volume: number, group: "UI" | "Ambience" | "Music" }

local AudioConfig: { [string]: Cue } = {
	-- Spatial workshop masters. Bundled layers remain active until each clip loads.
	Pump = { assetId = "", volume = 0.44, group = "UI" },
	Impact = { assetId = "", volume = 0.36, group = "UI" },
	Ratchet = { assetId = "", volume = 0.47, group = "UI" },
	Spray = { assetId = "", volume = 0.28, group = "UI" },
	-- UI
	Hover = { assetId = "", volume = 0.25, group = "UI" },
	Select = { assetId = "", volume = 0.45, group = "UI" },
	Confirm = { assetId = "", volume = 0.55, group = "UI" },
	Back = { assetId = "", volume = 0.4, group = "UI" },
	Error = { assetId = "", volume = 0.5, group = "UI" },
	Pickup = { assetId = "", volume = 0.42, group = "UI" },
	Install = { assetId = "", volume = 0.50, group = "UI" },
	-- Matchmaking
	QueueJoined = { assetId = "", volume = 0.6, group = "UI" },
	QueueLeft = { assetId = "", volume = 0.45, group = "UI" },
	MatchFound = { assetId = "", volume = 0.8, group = "UI" },
}

return AudioConfig
