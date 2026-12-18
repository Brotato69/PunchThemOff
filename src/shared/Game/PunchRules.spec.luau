--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PunchRules = require(script.Parent.PunchRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local GLOVE: Config.GloveSettings = {
	reach = 8,
	extendTime = 0.25,
	retractTime = 0.25,
	lagForgiveness = 0.1,
	startSlack = 0.1,
	runSlack = 0.5,
	missRecovery = 0.2,
	heldDistance = 2,
	heldHeight = 0.5,
	hitRadius = 1,
	bodyRadius = 1.5,
	bodyBelow = 3,
	bodyAbove = 2.5,
	standardMiddle = 3,
}

local FORWARD = Vector3.new(0, 0, -1)

describe("PunchRules.extension", function()
	it("starts and ends at the held spot", function()
		expect(PunchRules.extension(0, GLOVE)).toBe(0)
		expect(PunchRules.extension(0.5, GLOVE)).toBe(0)
		expect(PunchRules.extension(3, GLOVE)).toBe(0)
		expect(PunchRules.extension(-1, GLOVE)).toBe(0)
	end)

	it("is fully out when the extend time is over", function()
		expect(PunchRules.extension(0.2499, GLOVE)).toBeCloseTo(8, 2)
		expect(PunchRules.extension(0.25, GLOVE)).toBeCloseTo(8, 4)
	end)

	it("only moves outwards while extending, and only back while retracting", function()
		local last = 0
		for step = 1, 25 do
			local now = PunchRules.extension(step * 0.01, GLOVE)
			expect(now >= last).toBe(true)
			last = now
		end
		for step = 26, 50 do
			local now = PunchRules.extension(step * 0.01, GLOVE)
			expect(now <= last).toBe(true)
			last = now
		end
	end)

	it("knows when the glove is on its way out", function()
		expect(PunchRules.isExtending(0, GLOVE)).toBe(true)
		expect(PunchRules.isExtending(0.2, GLOVE)).toBe(true)
		expect(PunchRules.isExtending(0.25, GLOVE)).toBe(false)
		expect(PunchRules.isExtending(-0.1, GLOVE)).toBe(false)
	end)
end)

describe("PunchRules.canStart", function()
	it("lets the first punch start", function()
		expect(PunchRules.canStart(nil, false, GLOVE)).toBe(true)
		expect(PunchRules.canStart(nil, true, GLOVE)).toBe(true)
	end)

	it("waits until the glove is back, with a little slack for lag", function()
		expect(PunchRules.canStart(0.3, false, GLOVE)).toBe(false)
		expect(PunchRules.canStart(0.39, false, GLOVE)).toBe(false)
		expect(PunchRules.canStart(0.4, false, GLOVE)).toBe(true)
		expect(PunchRules.canStart(0.5, false, GLOVE)).toBe(true)
	end)

	it("waits a moment longer after a punch that missed", function()
		expect(PunchRules.canStart(0.5, true, GLOVE)).toBe(false)
		expect(PunchRules.canStart(0.59, true, GLOVE)).toBe(false)
		expect(PunchRules.canStart(0.6, true, GLOVE)).toBe(true)
	end)
end)

describe("PunchRules.lockTime", function()
	it("locks for the whole punch, and longer after a miss", function()
		expect(PunchRules.lockTime(false, GLOVE)).toBeCloseTo(0.5, 6)
		expect(PunchRules.lockTime(true, GLOVE)).toBeCloseTo(0.7, 6)
	end)
end)

describe("PunchRules.standardMiddle", function()
	it("puts every body's middle at the same height above its feet, whatever its size", function()
		-- A standard avatar: feet 3 studs below the middle of its root part.
		expect(PunchRules.standardMiddle(Vector3.new(1, 13, 2), 3, GLOVE)).toEqual(Vector3.new(1, 13, 2))
		-- A small avatar, and a tall one, standing on the same floor (y = 10).
		expect(PunchRules.standardMiddle(Vector3.new(0, 11.5, 0), 1.5, GLOVE)).toEqual(Vector3.new(0, 13, 0))
		expect(PunchRules.standardMiddle(Vector3.new(0, 15, 0), 5, GLOVE)).toEqual(Vector3.new(0, 13, 0))
	end)
end)

describe("PunchRules.flatDirection", function()
	it("keeps only the direction along the ground", function()
		local flat = PunchRules.flatDirection(Vector3.new(3, 5, 4))
		expect(flat.Y).toBe(0)
		expect(flat.Magnitude).toBeCloseTo(1, 4)
		expect(flat.X).toBeCloseTo(0.6, 4)
	end)

	it("faces forward when looking straight down", function()
		expect(PunchRules.flatDirection(Vector3.new(0, -1, 0))).toEqual(FORWARD)
	end)
end)

describe("PunchRules.hits", function()
	local held = PunchRules.heldPosition(Vector3.zero, FORWARD, GLOVE)

	it("holds the glove in front of the chest", function()
		expect(held).toEqual(Vector3.new(0, 0.5, -2))
	end)

	it("hits a body straight ahead within reach", function()
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, 0, -9), GLOVE)).toBe(true)
	end)

	it("misses a body beyond reach", function()
		-- The glove reaches 2 + 8 = 10 studs, plus its size and the body's: up to 12.5 studs away.
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, 0, -12.4), GLOVE)).toBe(true)
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, 0, -12.6), GLOVE)).toBe(false)
	end)

	it("misses a body to the side", function()
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(3, 0, -6), GLOVE)).toBe(false)
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(2, 0, -6), GLOVE)).toBe(true)
	end)

	it("only hits what the glove passed this step", function()
		expect(PunchRules.hits(held, FORWARD, 0, 2, Vector3.new(0, 0, -9), GLOVE)).toBe(false)
		expect(PunchRules.hits(held, FORWARD, 4, 8, Vector3.new(0, 0, -9), GLOVE)).toBe(true)
	end)

	it("misses a body far above or below", function()
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, 4, -6), GLOVE)).toBe(false)
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, -3, -6), GLOVE)).toBe(false)
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, 2, -6), GLOVE)).toBe(true)
	end)

	it("misses a body behind the puncher", function()
		expect(PunchRules.hits(held, FORWARD, 0, 8, Vector3.new(0, 0, 4), GLOVE)).toBe(false)
	end)
end)
