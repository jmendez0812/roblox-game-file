--[[
	Remembers the server's newest warnings and errors, for reports and the developer tests.
]]

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RingBuffer = require(ReplicatedStorage.Shared.DevTools.RingBuffer)

export type Entry = { time: number, isError: boolean, text: string }

local KEPT = 60

local entries: RingBuffer.RingBuffer<Entry> = RingBuffer.new(KEPT)
local connection: RBXScriptConnection? = nil

local ServerLog = {}

-- Entries since `time`, a value of os.clock, oldest first.
function ServerLog.since(time: number): { Entry }
	local found: { Entry } = {}
	for _, entry in entries.list() do
		if entry.time >= time then
			table.insert(found, entry)
		end
	end
	return found
end

-- The newest lines as text, marked [error] or [warn], oldest first.
function ServerLog.newest(count: number, maxLength: number): { string }
	local all = entries.list()
	local lines: { string } = {}
	for index = math.max(#all - count + 1, 1), #all do
		local entry = all[index]
		local kind = if entry.isError then "error" else "warn"
		table.insert(lines, string.sub(`[{kind}] {entry.text}`, 1, maxLength))
	end
	return lines
end

function ServerLog.start()
	connection = connection
		or LogService.MessageOut:Connect(function(text, kind)
			local isError = kind == Enum.MessageType.MessageError
			if isError or kind == Enum.MessageType.MessageWarning then
				entries.push({ time = os.clock(), isError = isError, text = text })
			end
		end)
end

return ServerLog
