local RateLimiter = require("../../src/server/Network/RateLimiter")
local TestKit = require("../TestKit")

local function newWithFakeClock(burst: number, perSecond: number)
	local time = 0
	local limiter = RateLimiter.new(burst, perSecond, function()
		return time
	end)
	return limiter, function(seconds: number)
		time += seconds
	end
end

return {
	{
		name = "allows the burst, then rejects",
		run = function()
			local limiter = newWithFakeClock(3, 1)
			for call = 1, 3 do
				TestKit.equal(limiter.tryConsume("a"), true, `call {call}`)
			end
			TestKit.equal(limiter.tryConsume("a"), false, "call 4")
		end,
	},
	{
		name = "refills over time but never beyond the burst",
		run = function()
			local limiter, advance = newWithFakeClock(2, 1)
			limiter.tryConsume("a")
			limiter.tryConsume("a")
			advance(0.5)
			TestKit.equal(limiter.tryConsume("a"), false, "after 0.5s")
			advance(0.5)
			TestKit.equal(limiter.tryConsume("a"), true, "after 1s")

			advance(1000)
			TestKit.equal(limiter.tryConsume("a"), true, "refilled 1")
			TestKit.equal(limiter.tryConsume("a"), true, "refilled 2")
			TestKit.equal(limiter.tryConsume("a"), false, "capped at burst")
		end,
	},
	{
		name = "one player cannot exhaust another player's allowance",
		run = function()
			local limiter = newWithFakeClock(1, 1)
			limiter.tryConsume("spammer")
			TestKit.equal(limiter.tryConsume("spammer"), false, "spammer")
			TestKit.equal(limiter.tryConsume("other"), true, "other")
		end,
	},
	{
		name = "forget clears a player's history",
		run = function()
			local limiter = newWithFakeClock(1, 1)
			limiter.tryConsume("a")
			limiter.forget("a")
			TestKit.equal(limiter.tryConsume("a"), true)
		end,
	},
}
