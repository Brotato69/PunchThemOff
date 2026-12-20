--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local RateLimiter = require(script.Parent.RateLimiter)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function newLimiter(): RateLimiter.RateLimiter
	return RateLimiter.new({
		buy = { burst = 3, perSecond = 1 },
		wave = { burst = 5, perSecond = 5 },
	})
end

-- How many of `count` requests, all at the same moment, were allowed.
local function allowedAtOnce(limiter: RateLimiter.RateLimiter, userId: number, kind: string, count: number, now: number)
	local allowed = 0
	for _ = 1, count do
		if limiter.allow(userId, kind, now) then
			allowed += 1
		end
	end
	return allowed
end

describe("RateLimiter.allow", function()
	it("lets a quick burst through, up to the size of the bucket, and refuses the rest", function()
		expect(allowedAtOnce(newLimiter(), 1, "buy", 10, 0)).toBe(3)
	end)

	it("lets requests through again as time passes", function()
		local limiter = newLimiter()
		expect(allowedAtOnce(limiter, 1, "buy", 10, 0)).toBe(3)
		-- One second later, one token has come back.
		expect(allowedAtOnce(limiter, 1, "buy", 10, 1)).toBe(1)
		-- Ten seconds later the bucket is full again, but never fuller.
		expect(allowedAtOnce(limiter, 1, "buy", 10, 11)).toBe(3)
	end)

	it("never lets a steady, slower pace be refused", function()
		local limiter = newLimiter()
		for second = 0, 60 do
			expect(limiter.allow(1, "buy", second)).toBe(true)
		end
	end)

	it("refuses a player who keeps going at more than the allowed pace", function()
		local limiter = newLimiter()
		local refused = 0
		-- Ten requests a second for ten seconds, where one a second is allowed.
		for tick = 0, 99 do
			if not limiter.allow(1, "buy", tick / 10) then
				refused += 1
			end
		end
		expect(refused > 80).toBe(true)
	end)

	it("keeps every player's bucket to themselves", function()
		local limiter = newLimiter()
		expect(allowedAtOnce(limiter, 1, "buy", 10, 0)).toBe(3)
		expect(allowedAtOnce(limiter, 2, "buy", 10, 0)).toBe(3)
	end)

	it("keeps every kind of request to itself", function()
		local limiter = newLimiter()
		expect(allowedAtOnce(limiter, 1, "buy", 10, 0)).toBe(3)
		expect(allowedAtOnce(limiter, 1, "wave", 10, 0)).toBe(5)
	end)

	it("always allows a kind that has no limit", function()
		expect(allowedAtOnce(newLimiter(), 1, "anything", 1000, 0)).toBe(1000)
	end)

	it("gives a player who left and came back a full bucket", function()
		local limiter = newLimiter()
		expect(allowedAtOnce(limiter, 1, "buy", 10, 0)).toBe(3)
		limiter.forget(1)
		expect(allowedAtOnce(limiter, 1, "buy", 10, 0)).toBe(3)
	end)

	it("does not get more tokens from a clock that went back", function()
		local limiter = newLimiter()
		expect(allowedAtOnce(limiter, 1, "buy", 10, 100)).toBe(3)
		expect(allowedAtOnce(limiter, 1, "buy", 10, 50)).toBe(0)
	end)
end)
