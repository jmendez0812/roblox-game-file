--[[
	Decides whether a value is legal paint. The server runs this on everything a client
	sends, so it must accept any input without throwing.
]]

local PaintConfig = require("../Config/PaintConfig")
local Types = require("../Types")

local PaintRules = {}

-- Returns a clean copy holding only known fields, or a stable error code.
function PaintRules.parse(value: unknown): Types.RemoteResult<Types.Paint>
	if type(value) ~= "table" then
		return { ok = false, error = "InvalidPaint" }
	end

	local colorHex = (value :: any).colorHex
	if
		type(colorHex) ~= "string"
		or #colorHex ~= 7
		or not string.match(colorHex, "^#%x%x%x%x%x%x$")
	then
		return { ok = false, error = "InvalidColor" }
	end

	local finish = (value :: any).finish
	if type(finish) ~= "string" or not PaintConfig.finishes[finish] then
		return { ok = false, error = "InvalidFinish" }
	end

	return {
		ok = true,
		value = { colorHex = string.upper(colorHex), finish = finish :: any },
	}
end

return PaintRules
