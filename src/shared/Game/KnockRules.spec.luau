--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local KnockRules = require(script.Parent.KnockRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local KNOCKBACK: Config.KnockbackSettings = { up = 28, side = 5, sideAt100 = 85, growth = 2 }
local KNOCKDOWN: Config.KnockdownSettings = {
	minDownSeconds = 0.6,
	lieSeconds = 0.2,
	stillSpeed = 3,
	maxDownSeconds = 3,
	comboSeconds = 1,
	checkSeconds = 0.05,
}
local FORWARD = Vector3.new(0, 0, -1)

describe("KnockRules.impulse", function()
	it("throws up and along the punch", function()
		expect(KnockRules.impulse(FORWARD, 0, KNOCKBACK)).toEqual(Vector3.new(0, 28, -5))
	end)

	it("throws at the full sideways speed at 100% damage", function()
		expect(KnockRules.impulse(FORWARD, 100, KNOCKBACK).Z).toBeCloseTo(-85, 4)
	end)

	it("grows slowly at first and steeply near 100%", function()
		-- 5 + 80 * 0.5^2 = 25: halfway there in damage is only a quarter of the way in speed.
		expect(KnockRules.sideSpeed(50, KNOCKBACK)).toBeCloseTo(25, 4)
		local first = KnockRules.sideSpeed(33, KNOCKBACK) - KnockRules.sideSpeed(0, KNOCKBACK)
		local third = KnockRules.sideSpeed(99, KNOCKBACK) - KnockRules.sideSpeed(66, KNOCKBACK)
		expect(third).toBeGreaterThan(first * 4)
	end)

	it("keeps growing past 100%", function()
		expect(KnockRules.sideSpeed(150, KNOCKBACK)).toBeGreaterThan(KnockRules.sideSpeed(100, KNOCKBACK))
	end)

	it("always throws equally high", function()
		expect(KnockRules.impulse(FORWARD, 0, KNOCKBACK).Y).toBe(28)
		expect(KnockRules.impulse(FORWARD, 400, KNOCKBACK).Y).toBe(28)
	end)

	it("only uses the direction along the ground", function()
		local impulse = KnockRules.impulse(Vector3.new(3, 9, 4), 0, KNOCKBACK)
		expect(impulse.X).toBeCloseTo(5 * 0.6, 4)
		expect(impulse.Z).toBeCloseTo(5 * 0.8, 4)
		expect(impulse.Y).toBe(28)
	end)

	it("treats negative damage as none", function()
		expect(KnockRules.sideSpeed(-5, KNOCKBACK)).toBe(5)
	end)
end)

describe("KnockRules.stillSince", function()
	it("starts counting when the body lies still over the floor", function()
		expect(KnockRules.stillSince(nil, 5, 1, true, KNOCKDOWN)).toBe(5)
	end)

	it("keeps the moment it started", function()
		expect(KnockRules.stillSince(4, 5, 1, true, KNOCKDOWN)).toBe(4)
	end)

	it("stops counting when the body moves or is over the water", function()
		expect(KnockRules.stillSince(4, 5, 10, true, KNOCKDOWN)).toBeNil()
		expect(KnockRules.stillSince(4, 5, 1, false, KNOCKDOWN)).toBeNil()
	end)
end)

describe("KnockRules.inCombo", function()
	it("lets follow-up hits land only in the first moments of a knockdown", function()
		expect(KnockRules.inCombo(10, 10, KNOCKDOWN)).toBe(true)
		expect(KnockRules.inCombo(10.9, 10, KNOCKDOWN)).toBe(true)
		expect(KnockRules.inCombo(11, 10, KNOCKDOWN)).toBe(false)
		expect(KnockRules.inCombo(15, 10, KNOCKDOWN)).toBe(false)
	end)
end)

describe("KnockRules.readyToStand", function()
	it("waits the shortest time after a hit, even lying still", function()
		expect(KnockRules.readyToStand(10.5, 10, 10.1, true, KNOCKDOWN)).toBe(false)
	end)

	it("gets up after lying still for a moment", function()
		expect(KnockRules.readyToStand(10.7, 10, 10.6, true, KNOCKDOWN)).toBe(false)
		expect(KnockRules.readyToStand(10.8, 10, 10.6, true, KNOCKDOWN)).toBe(true)
	end)

	it("does not get up while still moving", function()
		expect(KnockRules.readyToStand(11, 10, nil, true, KNOCKDOWN)).toBe(false)
	end)

	it("gets up after the longest wait over the floor, even when not lying still", function()
		expect(KnockRules.readyToStand(13, 10, nil, true, KNOCKDOWN)).toBe(true)
	end)

	it("never gets up over the water", function()
		expect(KnockRules.readyToStand(20, 10, nil, false, KNOCKDOWN)).toBe(false)
	end)
end)
