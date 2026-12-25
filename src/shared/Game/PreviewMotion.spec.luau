--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PreviewMotion = require(script.Parent.PreviewMotion)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Runs through the first `seconds` of a preview, a frame at a time.
local function each(seconds: number, look: (at: number) -> ())
	for frame = 0, math.floor(seconds * 60) do
		look(frame / 60)
	end
end

describe("PreviewMotion", function()
	it("turns all the way round, always a little further, from the item's best side", function()
		expect(PreviewMotion.turn(0)).toBe(PreviewMotion.STILL_TURN)
		local seen = 0
		local last = PreviewMotion.turn(0)
		each(12, function(at)
			local now = PreviewMotion.turn(at)
			expect(now >= 0 and now < 360).toBe(true)
			seen += (now - last) % 360
			last = now
		end)
		expect(seen > 360).toBe(true)
	end)

	it("punches with the glove now and then, and otherwise stands almost still", function()
		local farthest, nearest = 0, math.huge
		each(6, function(at)
			local out = PreviewMotion.glove(at)
			farthest = math.max(farthest, out)
			nearest = math.min(nearest, out)
		end)
		-- (The spring never gets shorter than it is on a player.)
		expect(nearest > 0).toBe(true)
		expect(farthest > 1.8 and farthest < 2.2).toBe(true)
		-- It does not begin with a punch: the buyer sees the glove first.
		expect(PreviewMotion.glove(0) < 1.2).toBe(true)
		expect(PreviewMotion.glove(1) < 1.2).toBe(true)
	end)

	it("stretches a spring smoothly out and back", function()
		local last = PreviewMotion.spring(0)
		local longest = 0
		each(4, function(at)
			local out = PreviewMotion.spring(at)
			expect(out > 0).toBe(true)
			expect(math.abs(out - last) < 0.2).toBe(true)
			longest = math.max(longest, out)
			last = out
		end)
		expect(longest > PreviewMotion.STILL_SPRING).toBe(true)
	end)

	it("bursts again and again: the star pops in, stays, and is gone before the next one", function()
		expect(PreviewMotion.burst(0).star).toBeCloseTo(0, 5)
		expect(PreviewMotion.burst(0.6).star).toBe(1)
		expect(PreviewMotion.burst(1.6).star).toBe(0)
		local rounds = 0
		each(6, function(at)
			local burst = PreviewMotion.burst(at)
			expect(burst.star >= 0 and burst.star < 1.2).toBe(true)
			expect(burst.spread >= 0 and burst.spread <= 1).toBe(true)
			expect(burst.left >= 0 and burst.left <= 1).toBe(true)
			rounds = math.max(rounds, burst.round)
		end)
		expect(rounds).toBe(3)
		-- The ring and the sparks are gone while the star still stands.
		expect(PreviewMotion.burst(0.8).left).toBe(0)
	end)

	it("shows the light, the medium and the heavy word in turn", function()
		local words = {}
		for count = 0, 4 do
			table.insert(words, PreviewMotion.word(PreviewMotion.burst(count * 1.7 + 0.5)))
		end
		expect(words).toEqual({ 1, 2, 3, 1, 2 })
	end)

	it("splashes: the column goes up and falls back, and the foam spreads until it is gone", function()
		expect(PreviewMotion.splash(0).column).toBeCloseTo(0, 5)
		expect(PreviewMotion.splash(0.3).column > 0.95).toBe(true)
		expect(PreviewMotion.splash(1.5).column).toBeCloseTo(0, 5)
		expect(PreviewMotion.splash(1.5).foam).toBe(0)
		each(5, function(at)
			local splash = PreviewMotion.splash(at)
			expect(splash.column > -1e-6 and splash.column <= 1).toBe(true)
			expect(splash.ring >= 0 and splash.ring <= 1).toBe(true)
			expect(splash.foam >= 0 and splash.foam <= 1).toBe(true)
			expect(splash.into >= 0).toBe(true)
		end)
	end)

	it("throws drops up and out, and lets them fall back into the water", function()
		local out, up = PreviewMotion.drop(0.3, 5, 2)
		expect(out).toBeCloseTo(0.6, 5)
		expect(up > 0.9).toBe(true)
		local _, later = PreviewMotion.drop(1.2, 5, 2)
		expect(later < 0).toBe(true)
	end)

	it("has a still moment with everything in it", function()
		expect(PreviewMotion.STILL_BURST.star).toBe(1)
		expect(PreviewMotion.STILL_BURST.left).toBe(1)
		expect(PreviewMotion.STILL_SPLASH.column).toBe(1)
		expect(PreviewMotion.STILL_SPLASH.foam).toBe(1)
	end)
end)
