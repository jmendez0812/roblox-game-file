--[[
	A list that keeps only its newest entries. Adding one is cheap and memory never grows.
]]

export type RingBuffer<T> = {
	push: (value: T) -> (),
	-- Oldest first.
	list: () -> { T },
	clear: () -> (),
}

local RingBuffer = {}

function RingBuffer.new<T>(capacity: number): RingBuffer<T>
	assert(capacity >= 1 and capacity % 1 == 0, "capacity must be a positive whole number")
	local entries: { T } = {}
	local nextIndex = 1

	return {
		push = function(value)
			entries[nextIndex] = value
			nextIndex = nextIndex % capacity + 1
		end,
		list = function()
			local result: { T } = {}
			-- Once full, the next one to be overwritten is the oldest.
			local first = if #entries < capacity then 1 else nextIndex
			for offset = 0, #entries - 1 do
				table.insert(result, entries[(first + offset - 1) % capacity + 1])
			end
			return result
		end,
		clear = function()
			table.clear(entries)
			nextIndex = 1
		end,
	}
end

return RingBuffer
