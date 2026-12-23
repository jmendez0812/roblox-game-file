-- Short, pitch-shaped layers from bundled clips. All voices belong to this stage.
local UI = require("./UiSounds")
local function voice(parent: Instance, name: string, clip: string, looped: boolean)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxasset://sounds/" .. clip
	sound.SoundGroup = UI.presentationGroup()
	sound.Looped = looped
	sound.Volume = 0
	sound.RollOffMinDistance = 17
	sound.RollOffMaxDistance = 85
	sound.Parent = parent
	return sound
end

return function(stage: any)
	local bed = voice(stage.model, "Room", "action_falling.ogg", true)
	bed.PlaybackSpeed = 0.43
	bed.Volume = 0.055
	bed:Play()
	local sweep = voice(stage.model, "Sweep", "action_falling.ogg", true)
	local hit = voice(stage.model, "Latch", "action_jump_land.mp3", false)
	local chord = voice(stage.model, "Signal", "volume_slider.ogg", false)
	local engines = {}
	for i, station in stage.stations do
		local motor = voice(station.emitter, "Rev", "volume_slider.ogg", true)
		local filter = Instance.new("EqualizerSoundEffect")
		filter.LowGain = 6
		filter.MidGain = -4
		filter.HighGain = -24
		filter.Parent = motor
		engines[i] = motor
	end
	local last = ""
	local note = -1
	return function(cue: string, age: number, side: number, celebrate: boolean)
		if cue ~= last then
			last = cue
			note = -1
			for _, motor in engines do
				motor:Stop()
			end
			sweep:Stop()
			chord:Stop()
			hit:Stop()
			if age < 0.5 and cue ~= "Still" then
				sweep:Play()
				hit.PlaybackSpeed = if celebrate then 0.57 else 0.87
				hit.Volume = if celebrate then 0.29 else 0.14
				hit:Play()
				if side > 0 then
					engines[side]:Play()
				end
			end
		end
		local pulse = math.sin(math.pi * math.clamp(age / 0.48, 0, 1))
		sweep.Volume = 0.18 * pulse
		sweep.PlaybackSpeed = 0.64 + age % 1
		if age > 0.48 and sweep.Playing then
			sweep:Stop()
		end
		if side > 0 then
			local motor = engines[side]
			local rev = math.sin(math.pi * math.clamp(age / 1.45, 0, 1))
			motor.PlaybackSpeed = 0.23 + 0.31 * rev
			motor.Volume = 0.145 * rev
			if age > 1.45 and motor.Playing then
				motor:Stop()
			end
		end
		if celebrate or cue == "Open" or cue == "Scores" then
			local beat = math.floor(age / 0.24)
			if beat ~= note and beat < (if celebrate then 3 else 1) then
				note = beat
				chord.PlaybackSpeed = ({ 0.8, 1, 1.2 })[beat + 1]
				chord.Volume = 0.18
				chord:Play()
			end
		end
	end
end
