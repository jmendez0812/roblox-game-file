--[[
	Plays interface sound cues from AudioConfig on this client. Cues without a sound yet are silent,
	so the interface can call them already. One Sound per cue is created on first use and reused.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)

local sounds: { [string]: Sound } = {}
local groups: { [string]: SoundGroup } = {}
-- From the settings screen, 0 to 1.
local masterVolume = 1

local UiSounds = {}

local function getGroup(name: string): SoundGroup
	local group = groups[name]
	if not group then
		local created = Instance.new("SoundGroup")
		created.Name = `Lobby{name}`
		created.Volume = masterVolume
		created.Parent = SoundService
		groups[name] = created
		group = created
	end
	return group
end

function UiSounds.workshopGroup(): SoundGroup
	return getGroup("Workshop")
end

function UiSounds.presentationGroup(): SoundGroup
	return getGroup("Presentation")
end

function UiSounds.play(cue: string)
	local config = AudioConfig[cue]
	if not config or config.assetId == "" then
		return
	end
	local sound = sounds[cue]
	if not sound then
		local created = Instance.new("Sound")
		created.Name = cue
		created.SoundId = config.assetId
		created.Volume = config.volume
		created.SoundGroup = getGroup(config.group)
		created.Parent = SoundService
		sounds[cue] = created
		sound = created
	end
	-- A little variation keeps repeated clicks from sounding mechanical.
	sound.PlaybackSpeed = 0.97 + math.random() * 0.06
	SoundService:PlayLocalSound(sound)
end

function UiSounds.setVolume(volume: number)
	masterVolume = math.clamp(volume, 0, 1)
	for _, group in groups do
		group.Volume = masterVolume
	end
end

-- Whether any cue has a real sound yet.
function UiSounds.hasSounds(): boolean
	for _, config in AudioConfig do
		if config.assetId ~= "" then
			return true
		end
	end
	return false
end

return UiSounds
