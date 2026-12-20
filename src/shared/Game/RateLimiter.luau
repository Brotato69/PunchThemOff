--!strict

-- (Taken from Bombastic.) How often each player may send each kind of request. Every (player, request) pair has its
-- own bucket of "tokens": a request spends one, and tokens come back at a steady pace up to the size of the bucket. So a
-- real player pressing a button a few times quickly is never refused, while someone sending hundreds a second runs dry
-- and is ignored. Plain arithmetic on the time it is given, so every rule can be tested.

-- How many requests may come in a quick burst, and how many per second are allowed over a longer time.
export type Limit = {
	burst: number,
	perSecond: number,
}

export type RateLimiter = {
	-- Whether this player may send this kind of request right now. If so, it counts as sent. A kind that has no limit
	-- is always allowed.
	allow: (userId: number, kind: string, now: number) -> boolean,
	-- Forgets a player (when they leave).
	forget: (userId: number) -> (),
}

type Bucket = {
	tokens: number,
	at: number,
}

local RateLimiterModule = {}

function RateLimiterModule.new(limits: { [string]: Limit }): RateLimiter
	local buckets: { [number]: { [string]: Bucket } } = {}

	local self = {} :: RateLimiter

	function self.allow(userId: number, kind: string, now: number): boolean
		local limit = limits[kind]
		if limit == nil then
			return true
		end

		local mine = buckets[userId]
		if mine == nil then
			mine = {}
			buckets[userId] = mine
		end

		local bucket = mine[kind]
		if bucket == nil then
			bucket = { tokens = limit.burst, at = now }
			mine[kind] = bucket
		end

		-- Tokens that came back since the last time. (A clock that went back counts as no time passing.)
		local passed = math.max(0, now - bucket.at)
		bucket.tokens = math.min(limit.burst, bucket.tokens + passed * limit.perSecond)
		bucket.at = math.max(bucket.at, now)

		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	function self.forget(userId: number)
		buckets[userId] = nil
	end

	return self
end

return RateLimiterModule
