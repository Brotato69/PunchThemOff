--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local OwnHits = require(script.Parent.OwnHits)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local STILL = Vector3.zero

-- A body: one block of 2 by 5 by 1 studs, this far in front of the glove (the glove goes along -Z) and this far aside.
local function bodyAt(ahead: number, aside: number?): AdaptiveHitboxes.Snapshot
	return AdaptiveHitboxes.snapshot({
		{ frame = CFrame.new(aside or 0, 0, -ahead), size = Vector3.new(2, 5, 1) },
	})
end

-- Where the glove is, this far out.
local function out(studs: number): Vector3
	return Vector3.new(0, 0, -studs)
end

local function newHits(): OwnHits.OwnHits
	return OwnHits.new(Config.glove)
end

describe("OwnHits", function()
	it("shows a hit the moment the glove touches somebody who stands still", function()
		local hits, victim = newHits(), Instance.new("Model")
		-- (The glove is 1.15 studs round, and the front of the body is 4.5 studs away.)
		expect(hits.moved(1, victim, out(0), out(2), bodyAt(5), STILL)).toBeNil()
		local point = hits.moved(1, victim, out(2), out(4), bodyAt(5), STILL)
		assert(point ~= nil, "it touches")
		expect(math.abs(point.Z + 4.5) < 0.01).toBe(true)
	end)

	it("shows a hit on somebody right in front of the player before the glove has moved", function()
		local hits, victim = newHits(), Instance.new("Model")
		expect(hits.moved(1, victim, out(0), out(0), bodyAt(1.5), STILL)).never.toBeNil()
	end)

	it("shows every hit once, whoever comes first: the touch or the server's answer", function()
		local hits, one, other = newHits(), Instance.new("Model"), Instance.new("Model")
		expect(hits.moved(1, one, out(0), out(4), bodyAt(5), STILL)).never.toBeNil()
		expect(hits.moved(1, one, out(4), out(6), bodyAt(5), STILL)).toBeNil()
		expect(hits.confirmed(1, one)).toBe(false)
		expect(hits.confirmed(1, one)).toBe(false)

		expect(hits.confirmed(1, other)).toBe(true)
		expect(hits.moved(1, other, out(4), out(6), bodyAt(6), STILL)).toBeNil()
	end)

	it("shows the hits of the next punch again", function()
		local hits, victim = newHits(), Instance.new("Model")
		for press = 1, 12 do
			expect(hits.moved(press, victim, out(0), out(4), bodyAt(5), STILL)).never.toBeNil()
			expect(hits.confirmed(press, victim)).toBe(false)
		end
		-- A late answer about a punch from before still finds that it was shown.
		expect(hits.confirmed(10, victim)).toBe(false)
	end)

	it("waits for the server when somebody may have run out of the way", function()
		local hits, victim = newHits(), Instance.new("Model")
		for studs = 0, 7 do
			expect(hits.moved(1, victim, out(studs), out(studs + 1), bodyAt(5), Vector3.new(4, 0, 0))).toBeNil()
		end
		-- And then shows it when the server says it was a hit.
		expect(hits.confirmed(1, victim)).toBe(true)
	end)

	it("waits for the server when the glove only touches where somebody will be", function()
		local hits, victim = newHits(), Instance.new("Model")
		for studs = 0, 7 do
			expect(hits.moved(1, victim, out(studs), out(studs + 1), bodyAt(5, -4), Vector3.new(4, 0, 0))).toBeNil()
		end
	end)

	it("shows a hit on somebody who runs towards the player when it touches them as they are drawn", function()
		local hits, victim = newHits(), Instance.new("Model")
		local ahead = Vector3.new(0, 0, 3)
		-- It passes where they are by now first.
		expect(hits.moved(1, victim, out(0), out(3), bodyAt(7), ahead)).toBeNil()
		expect(hits.moved(1, victim, out(3), out(5), bodyAt(7), ahead)).toBeNil()
		expect(hits.moved(1, victim, out(5), out(6), bodyAt(7), ahead)).never.toBeNil()
	end)

	it("shows a hit on somebody who runs away once the glove has caught up with them", function()
		local hits, victim = newHits(), Instance.new("Model")
		local ahead = Vector3.new(0, 0, -3)
		expect(hits.moved(1, victim, out(0), out(3), bodyAt(4), ahead)).toBeNil()
		expect(hits.moved(1, victim, out(3), out(5), bodyAt(4), ahead)).toBeNil()
		local point = hits.moved(1, victim, out(5), out(6), bodyAt(4), ahead)
		assert(point ~= nil, "it caught up")
		-- (Shown where it touched the drawn body.)
		expect(math.abs(point.Z + 3.5) < 0.01).toBe(true)
	end)
end)
