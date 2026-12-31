--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local HitPop = require(script.Parent.HitPop)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local GRAVITY = 196.2
local PLACE = Vector3.new(10, 50, -20)
local settings = Config.effects

local function moveAt(damage: number, from: Vector3?): Vector3?
	local impulse = KnockRules.impulse(Vector3.xAxis, damage, Config.knockback)
	return HitPop.move(from or PLACE, PLACE, impulse, GRAVITY, settings)
end

describe("HitPop.move", function()
	it("sends the body up and along the punch, to where it flies a moment after the hit", function()
		local move = moveAt(33)
		assert(move ~= nil, "it moves")
		local side = KnockRules.sideSpeed(33, Config.knockback) * settings.popFlightSeconds
		expect(math.abs(move.X - side) < 1e-3).toBe(true)
		expect(move.Y > 1).toBe(true)
		expect(math.abs(move.Z) < 1e-3).toBe(true)
	end)

	it("never sends it further than the longest pop, however hard the punch", function()
		for _, damage in { 66, 99, 132, 200 } do
			local move = moveAt(damage)
			assert(move ~= nil, "it moves")
			expect(Vector3.new(move.X, 0, move.Z).Magnitude <= settings.popMostStuds + 1e-3).toBe(true)
			expect(move.Y > 0).toBe(true)
		end
	end)

	it("makes up for a body that is drawn a little behind where it was hit", function()
		local behind = PLACE - Vector3.new(0, 0, 3)
		local move, straight = moveAt(33, behind), moveAt(33)
		assert(move ~= nil and straight ~= nil, "it moves")
		expect(((behind + move) - (PLACE + straight)).Magnitude < 1e-3).toBe(true)
	end)

	it("leaves a body alone that is drawn somewhere else altogether", function()
		expect(moveAt(33, PLACE + Vector3.new(settings.popMostGap + 1, 0, 0))).toBeNil()
	end)
end)

describe("HitPop.share", function()
	it("runs from nothing to all of the move, fast at first", function()
		expect(HitPop.share(-1, settings)).toBe(0)
		expect(HitPop.share(0, settings)).toBe(0)
		expect(HitPop.share(settings.popSeconds / 2, settings) > 0.6).toBe(true)
		expect(HitPop.share(settings.popSeconds, settings)).toBe(1)
		expect(HitPop.share(settings.popSeconds * 3, settings)).toBe(1)
		local before = 0
		for step = 1, 10 do
			local share = HitPop.share(settings.popSeconds * step / 10, settings)
			expect(share > before).toBe(true)
			before = share
		end
	end)
end)
