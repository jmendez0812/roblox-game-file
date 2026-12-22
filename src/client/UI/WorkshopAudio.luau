-- All source clips ship with Roblox. Shape short spatial layers per job.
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
local function filter(s: Sound, low: number, mid: number, high: number)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = low
	eq.MidGain = mid
	eq.HighGain = high
	eq.Parent = s
end
function Audio.lift(frame: Model, console: BasePart)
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
			hum:Play()
			motor:Play()
			lock.PlaybackSpeed = 1.5
			lock:Play()
		elseif motor.Playing or hum.Playing then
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
	local trigger =
		sound(body, if spray then "Air" else "Hammer", "action_jump_land.mp3", 1.8, 0.24)
	local motor = sound(body, "Drive", "action_falling.ogg", if spray then 1.8 else 1.24, 0.26)
	filter(motor, -18, 3, if spray then 5 else -4)
	local count = 0
	return function(t: number)
		local on = t > 0.19 and t < 0.83
		if on and not motor.Playing then
			motor:Play()
		elseif not on and motor.Playing then
			motor:Stop()
		end
		if not on or spray then
			return
		end
		local n = math.floor(t * (if kind == "Suspension" or kind == "Aero" then 6 else 29))
		if n > count then
			count = n
			trigger.PlaybackSpeed = if n % 2 == 0 then 1.52 else 2.04
			trigger:Play()
		end
	end
end
return Audio
