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
	settleSeconds = 0.35,
	settleStuds = 5.5,
	drawnLateSeconds = 0.2,
	startSlack = 0.1,
	runSlack = 0.5,
	missRecovery = 0.2,
	heldDistance = 2,
	heldHeight = 0.5,
	standardChestDepth = 1,
	heldChestShare = 0.25,
	heldMostHeight = 4.3,
	hitRadius = 1,
	bodyContactTolerance = 0.15,
	bodyRadius = 1.5,
	bodyBelow = 3,
	bodyAbove = 2.5,
	standardMiddle = 3,
	clashHopDistance = 2.5,
	clashHopHeight = 1.5,
	clashHopSeconds = 0.35,
	pressLimit = { burst = 5, perSecond = 5 },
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

	-- Whether a glove going from `reached` to `reaches` studs out touches a target at `target`.
	local function hits(reached: number, reaches: number, target: Vector3): boolean
		local from = PunchRules.glovePosition(held, FORWARD, reached)
		return PunchRules.hits(from, PunchRules.glovePosition(held, FORWARD, reaches), target, GLOVE)
	end

	it("holds the glove in front of the chest", function()
		expect(held).toEqual(Vector3.new(0, 0.5, -2))
	end)

	it("hits a body straight ahead within reach", function()
		expect(hits(0, 8, Vector3.new(0, 0, -9))).toBe(true)
	end)

	it("misses a body beyond reach", function()
		-- The glove reaches 2 + 8 = 10 studs, plus its size and the body's: up to 12.5 studs away.
		expect(hits(0, 8, Vector3.new(0, 0, -12.4))).toBe(true)
		expect(hits(0, 8, Vector3.new(0, 0, -12.6))).toBe(false)
	end)

	it("misses a body to the side", function()
		expect(hits(0, 8, Vector3.new(3, 0, -6))).toBe(false)
		expect(hits(0, 8, Vector3.new(2, 0, -6))).toBe(true)
	end)

	it("only hits what the glove passed this step", function()
		expect(hits(0, 2, Vector3.new(0, 0, -9))).toBe(false)
		expect(hits(4, 8, Vector3.new(0, 0, -9))).toBe(true)
	end)

	it("misses a body far above or below", function()
		expect(hits(0, 8, Vector3.new(0, 4, -6))).toBe(false)
		expect(hits(0, 8, Vector3.new(0, -3, -6))).toBe(false)
		expect(hits(0, 8, Vector3.new(0, 2, -6))).toBe(true)
	end)

	it("misses a body behind the puncher", function()
		expect(hits(0, 8, Vector3.new(0, 0, 4))).toBe(false)
	end)
end)

describe("PunchRules for glove clashes", function()
	it("follows the glove on its way out, and keeps it fully out after", function()
		expect(PunchRules.outward(0, GLOVE)).toBe(0)
		expect(PunchRules.outward(0.1, GLOVE)).toBeCloseTo(PunchRules.extension(0.1, GLOVE), 5)
		expect(PunchRules.outward(0.25, GLOVE)).toBe(8)
		expect(PunchRules.outward(0.4, GLOVE)).toBe(8)
	end)

	it("springs a clashed glove straight back in the retract time, slowly at first", function()
		expect(PunchRules.springBack(4, 0, GLOVE)).toBe(4)
		expect(PunchRules.springBack(4, -1, GLOVE)).toBe(4)
		expect(PunchRules.springBack(4, 0.125, GLOVE)).toBeCloseTo(3, 5)
		expect(PunchRules.springBack(4, 0.25, GLOVE)).toBe(0)
		expect(PunchRules.springBack(4, 1, GLOVE)).toBe(0)
	end)

	it("locks a clashed punch until the glove is back and the hop has landed, whichever is later", function()
		-- The hop (0.35 s) outlasts the spring back (0.25 s).
		expect(PunchRules.clashLockTime(0.1, GLOVE)).toBeCloseTo(0.45, 5)
		local quickHop = table.clone(GLOVE)
		quickHop.clashHopSeconds = 0.1
		expect(PunchRules.clashLockTime(0.1, quickHop)).toBeCloseTo(0.35, 5)
		expect(PunchRules.clashLockTime(-1, GLOVE)).toBeCloseTo(0.35, 5)
	end)

	it("lets a new punch start a moment early, for lag", function()
		expect(PunchRules.mayStartAfter(nil, 0.5, GLOVE)).toBe(true)
		expect(PunchRules.mayStartAfter(0.41, 0.5, GLOVE)).toBe(true)
		expect(PunchRules.mayStartAfter(0.39, 0.5, GLOVE)).toBe(false)
	end)

	it("measures how far a point is from a stretch", function()
		local from, to = Vector3.zero, Vector3.new(10, 0, 0)
		expect(PunchRules.distanceToStretch(Vector3.new(5, 3, 0), from, to)).toBeCloseTo(3, 5)
		expect(PunchRules.distanceToStretch(Vector3.new(-4, 3, 0), from, to)).toBeCloseTo(5, 5)
		expect(PunchRules.distanceToStretch(Vector3.new(13, 4, 0), from, to)).toBeCloseTo(5, 5)
		-- A stretch with no length is a point.
		expect(PunchRules.distanceToStretch(Vector3.new(1, 1, 0), from, from)).toBeCloseTo(math.sqrt(2), 5)
	end)

	it("lets two gloves touch when their middles come within two glove sizes (2 studs)", function()
		local a = Vector3.zero
		local function touching(b: Vector3): boolean
			local touch = PunchRules.glovesTouch(a, a, b, b, GLOVE)
			return touch
		end
		expect(touching(Vector3.new(2, 0, 0))).toBe(true)
		expect(touching(Vector3.new(2.01, 0, 0))).toBe(false)
		-- In any direction, above and below too.
		expect(touching(Vector3.new(0, 1.9, 0))).toBe(true)
		expect(touching(Vector3.new(1.5, 1.5, 0))).toBe(false)
		local _, distance = PunchRules.glovesTouch(a, a, Vector3.new(0, 1.5, 0), Vector3.new(0, 1.5, 0), GLOVE)
		expect(distance).toBeCloseTo(1.5, 5)
	end)

	it("counts gloves that went through each other between two looks (lag forgiveness)", function()
		-- Head on: since the last look the gloves have passed through each other, and are now 6 studs apart.
		local aFrom, a = Vector3.new(0, 0, -4), Vector3.new(0, 0, 3)
		local bFrom, b = Vector3.new(0, 0, 4), Vector3.new(0, 0, -3)
		expect((PunchRules.glovesTouch(a, aFrom, b, bFrom, GLOVE))).toBe(true)
		-- One glove went right past the other, which was standing still 1.5 studs to the side.
		expect(
			(
				PunchRules.glovesTouch(
					Vector3.new(0, 0, 6),
					Vector3.new(0, 0, -6),
					Vector3.new(1.5, 0, 0),
					Vector3.new(1.5, 0, 0),
					GLOVE
				)
			)
		).toBe(true)
		-- Gloves passing 2.2 studs apart never touch.
		expect(
			(
				PunchRules.glovesTouch(
					Vector3.new(0, 0, 6),
					Vector3.new(0, 0, -6),
					Vector3.new(2.2, 0, -6),
					Vector3.new(2.2, 0, 6),
					GLOVE
				)
			)
		).toBe(false)
	end)

	it("puts a glove that far out along the way it goes", function()
		local spot = PunchRules.glovePosition(Vector3.new(1, 2, 3), FORWARD, 4)
		expect((spot - Vector3.new(1, 2, -1)).Magnitude < 1e-6).toBe(true)
	end)
end)
