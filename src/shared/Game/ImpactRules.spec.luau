--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ImpactRules = require(script.Parent.ImpactRules)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SETTINGS: Config.ImpactSettings = {
	fullHitDamage = 99,
	smallestHit = 0.35,
	biggestHit = 2,
	shakeStuds = 0.9,
	shakeSeconds = 0.3,
	shakeExtraSeconds = 0.2,
	zoomDegrees = 5,
	zoomInSeconds = 0.05,
	zoomOutSeconds = 0.3,
	attackerShare = 0.4,
	clashSize = 0.35,
	quietestHit = 0.6,
	loudestHit = 1.3,
}

describe("ImpactRules", function()
	it("makes every punch a bigger hit than the one before", function()
		local first = ImpactRules.size(33, SETTINGS)
		local second = ImpactRules.size(66, SETTINGS)
		local third = ImpactRules.size(99, SETTINGS)
		local fourth = ImpactRules.size(132, SETTINGS)
		expect(first).toBe(0.35)
		expect(second).toBeCloseTo(2 / 3, 5)
		expect(third).toBe(1)
		expect(fourth).toBeCloseTo(4 / 3, 5)
	end)

	it("keeps hits between the smallest and the biggest size", function()
		expect(ImpactRules.size(1, SETTINGS)).toBe(0.35)
		expect(ImpactRules.size(1000, SETTINGS)).toBe(2)
		expect(ImpactRules.size(0, SETTINGS)).toBe(0.35)
		expect(ImpactRules.size(-5, SETTINGS)).toBe(0.35)
		expect(ImpactRules.size(0 / 0, SETTINGS)).toBe(0.35)
	end)

	it("draws bigger hits bigger, but more slowly than they grow", function()
		expect(ImpactRules.drawScale(1)).toBe(1)
		expect(ImpactRules.drawScale(0.36)).toBeCloseTo(0.6, 5)
		expect(ImpactRules.drawScale(2)).toBeCloseTo(math.sqrt(2), 5)
		expect(ImpactRules.drawScale(-1)).toBe(0)
	end)

	it("makes bigger hits louder, between the quietest and the loudest", function()
		expect(ImpactRules.loudness(0.35, SETTINGS)).toBe(0.6)
		expect(ImpactRules.loudness(1, SETTINGS)).toBe(1)
		expect(ImpactRules.loudness(2, SETTINGS)).toBe(1.3)
		expect(ImpactRules.loudness(0.64, SETTINGS)).toBeCloseTo(0.8, 5)
	end)

	it("shakes the player who was hit fully, and the puncher a little", function()
		local victim = ImpactRules.shake(1, 1, SETTINGS)
		expect(victim.studs).toBeCloseTo(0.9, 5)
		expect(victim.seconds).toBeCloseTo(0.5, 5)
		local puncher = ImpactRules.shake(1, SETTINGS.attackerShare, SETTINGS)
		expect(puncher.studs).toBeCloseTo(0.36, 5)
		expect(puncher.seconds).toBeCloseTo(0.5, 5)
		expect(ImpactRules.shake(2, 1, SETTINGS).studs).toBeCloseTo(1.8, 5)
		expect(ImpactRules.shake(1, -1, SETTINGS).studs).toBe(0)
	end)

	it("fades the shake out evenly", function()
		local shake = ImpactRules.shake(1, 1, SETTINGS)
		expect(ImpactRules.shakeStrength(shake, 0)).toBeCloseTo(0.9, 5)
		expect(ImpactRules.shakeStrength(shake, 0.25)).toBeCloseTo(0.45, 5)
		expect(ImpactRules.shakeStrength(shake, 0.5)).toBe(0)
		expect(ImpactRules.shakeStrength(shake, -0.1)).toBe(0)
	end)

	it("zooms in quickly and eases back out", function()
		local zoom = ImpactRules.zoom(1, 1, SETTINGS)
		expect(zoom.degrees).toBe(5)
		expect(ImpactRules.zoomOffset(zoom, 0)).toBe(0)
		expect(ImpactRules.zoomOffset(zoom, 0.025)).toBeCloseTo(2.5, 5)
		expect(ImpactRules.zoomOffset(zoom, 0.05)).toBeCloseTo(5, 5)
		expect(ImpactRules.zoomOffset(zoom, 0.2)).toBeCloseTo(1.25, 5)
		expect(ImpactRules.zoomOffset(zoom, 0.35)).toBe(0)
		expect(ImpactRules.zoom(1, SETTINGS.attackerShare, SETTINGS).degrees).toBeCloseTo(2, 5)
	end)

	it("lasts as long as the longer of the shake and the zoom", function()
		local shake = ImpactRules.shake(1, 1, SETTINGS)
		local zoom = ImpactRules.zoom(1, 1, SETTINGS)
		expect(ImpactRules.totalSeconds(shake, zoom)).toBeCloseTo(0.5, 5)
		local small = ImpactRules.shake(0.35, 1, SETTINGS)
		expect(ImpactRules.totalSeconds(small, zoom)).toBeCloseTo(0.37, 5)
	end)
end)
