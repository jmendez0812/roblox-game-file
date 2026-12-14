--[[
	Token bucket rate limiter.

	Each key starts with `burst` tokens and regains `perSecond` tokens each second, up to
	`burst`. The clock is injectable so tests do not need to wait.
]]

type Bucket = { tokens: number, updatedAt: number }

export type RateLimiter = {
	tryConsume: (key: unknown) -> boolean,
	forget: (key: unknown) -> (),
}

local RateLimiter = {}

function RateLimiter.new(burst: number, perSecond: number, clock: (() -> number)?): RateLimiter
	assert(burst >= 1, "burst must be at least 1")
	assert(perSecond > 0, "perSecond must be positive")

	local now = clock or os.clock
	local buckets: { [unknown]: Bucket } = {}

	local function tryConsume(key: unknown): boolean
		local time = now()
		local bucket = buckets[key]
		if not bucket then
			bucket = { tokens = burst, updatedAt = time }
			buckets[key] = bucket
		end

		bucket.tokens = math.min(burst, bucket.tokens + (time - bucket.updatedAt) * perSecond)
		bucket.updatedAt = time

		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	-- Call when a player leaves, so buckets do not accumulate for the server's lifetime.
	local function forget(key: unknown)
		buckets[key] = nil
	end

	return { tryConsume = tryConsume, forget = forget }
end

return RateLimiter
