local Config = require(game.ReplicatedStorage.Shared.Config.AudioConfig)
local UI = require("./UiSounds")
local Audio = {}
local function sound(part: BasePart, name: string, clip: string, speed: number, volume: number)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxasset://sounds/" .. clip
	s.PlaybackSpeed = speed
	s.Volume = volume
	s.RollOffMinDistance = 7
	s.RollOffMaxDistance = 40
	s.SoundGroup = UI.workshopGroup()
	s.Parent = part
	return s
end
local function master(part: BasePart, key: string, looped: boolean): Sound?
	local cue = Config[key]
	if cue.assetId == "" then
		return nil
	end
	local clip = sound(part, key .. "Foley", "action_falling.ogg", 1, cue.volume)
	clip.SoundId = cue.assetId
	clip.Looped = looped
	return clip
end
local function filter(s: Sound, low: number, mid: number, high: number)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = low
	eq.MidGain = mid
	eq.HighGain = high
	eq.Parent = s
end
function Audio.lift(frame: Model, console: BasePart)
	local pump = master(console, "Pump", true)
	local motor = sound(console, "Pump", "action_falling.ogg", 0.52, 0.39)
	filter(motor, 7, 2, -32)
	local hum = sound(console, "Motor", "volume_slider.ogg", 0.32, 0.12)
	filter(hum, 3, -6, -28)
	local lock = sound(console, "Pawl", "action_jump_land.mp3", 0.84, 0.33)
	motor.Looped = true
	hum.Looped = true
	local function update()
		local state = frame:GetAttribute("State")
		if state == "Raising" or state == "Lowering" then
			local raise = state == "Raising"
			motor.PlaybackSpeed = if raise then 0.76 else 0.48
			hum.PlaybackSpeed = if raise then 0.39 else 0.28
			if pump and pump.IsLoaded then
				pump.PlaybackSpeed = if raise then 1 else 0.79
				pump:Play()
			else
				hum:Play()
				motor:Play()
			end
			lock.PlaybackSpeed = 1.5
			lock:Play()
		elseif motor.Playing or hum.Playing or (pump and pump.Playing) then
			if pump then
				pump:Stop()
			end
			motor:Stop()
			hum:Stop()
			lock.PlaybackSpeed = 0.76
			lock:Play()
		end
	end
	frame:GetAttributeChangedSignal("State"):Connect(update)
	update()
end
function Audio.tool(body: BasePart, kind: string)
	local spray = kind == "Paint"
	local ratchet = kind == "Suspension" or kind == "Aero"
	local clip =
		master(body, if spray then "Spray" elseif ratchet then "Ratchet" else "Impact", spray)
	local trigger =
		sound(body, if spray then "Air" else "Hammer", "action_jump_land.mp3", 1.8, 0.24)
	local motor = sound(body, "Drive", "action_falling.ogg", if spray then 1.8 else 1.24, 0.26)
	filter(motor, -18, 3, if spray then 5 else -4)
	local last = -1
	local tickIndex = -1
	return function(on: boolean, stroke: number, progress: number)
		if not on then
			motor:Stop()
			trigger:Stop()
			if clip then
				clip:Stop()
			end
			return
		end
		if clip and clip.IsLoaded then
			motor:Stop()
			trigger:Stop()
			if spray and not clip.Playing or not spray and stroke ~= last then
				clip.PlaybackSpeed = if spray then 1 elseif ratchet then 1.04 else 1.18
				clip:Play()
				last = stroke
			end
			return
		end
		if not motor.Playing then
			motor:Play()
		end
		local pulse = stroke * 10 + math.floor(progress * (if ratchet then 2 else 7))
		if not spray and pulse ~= tickIndex then
			tickIndex = pulse
			trigger.PlaybackSpeed = if pulse % 2 == 0 then 1.52 else 2.04
			trigger:Play()
		end
	end
end
return Audio
