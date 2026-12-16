--[[
	Remembers the last seconds of driving as a few numbers per moment. It stays on this device until
	the player sends a report, and it never holds pictures, sound or chat.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DevToolsConfig = require(ReplicatedStorage.Shared.Config.DevToolsConfig)
local RingBuffer = require(ReplicatedStorage.Shared.DevTools.RingBuffer)
local Telemetry = require("./Telemetry")

local recorder = DevToolsConfig.recorder
local samples: RingBuffer.RingBuffer<{ number }> =
	RingBuffer.new(recorder.seconds * recorder.samplesPerSecond)

local FlightRecorder = {}

-- A copy, oldest first, with each moment's age in seconds.
function FlightRecorder.snapshot(): { { number } }
	local now = os.clock()
	local copy: { { number } } = {}
	for _, sample in samples.list() do
		local moment = table.clone(sample)
		moment[1] = now - moment[1]
		table.insert(copy, moment)
	end
	return copy
end

function FlightRecorder.start()
	local wait = 1 / recorder.samplesPerSecond
	local elapsed = 0
	RunService.PostSimulation:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= wait then
			-- Not reset to 0, or the rate would drift below the one that was asked for.
			elapsed %= wait
			samples.push(Telemetry.sample())
		end
	end)
end

return FlightRecorder
