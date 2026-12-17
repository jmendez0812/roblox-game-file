--[[
	Remembers this client's newest warnings and errors, to send with a report.
]]

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevToolsConfig = require(ReplicatedStorage.Shared.Config.DevToolsConfig)
local RingBuffer = require(ReplicatedStorage.Shared.DevTools.RingBuffer)

local ROBLOX_MARK = "[Roblox]"
local limits = DevToolsConfig.report
local lines: RingBuffer.RingBuffer<string> = RingBuffer.new(limits.maxLogLines)

local ClientLog = {}

function ClientLog.list(): { string }
	return lines.list()
end

function ClientLog.start()
	LogService.MessageOut:Connect(function(text, kind)
		-- Problems in Roblox's own interface, which say nothing about the game.
		if string.sub(text, 1, #ROBLOX_MARK) == ROBLOX_MARK then
			return
		end
		if kind == Enum.MessageType.MessageError then
			lines.push(string.sub(`[error] {text}`, 1, limits.maxLogLength))
		elseif kind == Enum.MessageType.MessageWarning then
			lines.push(string.sub(`[warn] {text}`, 1, limits.maxLogLength))
		end
	end)
end

return ClientLog
