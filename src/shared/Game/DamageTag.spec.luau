--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DamageTag = require(script.Parent.DamageTag)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local WHITE, YELLOW, ORANGE, RED = DamageTag.COLORS[1], DamageTag.COLORS[2], DamageTag.COLORS[3], DamageTag.COLORS[4]

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 1e-4 and math.abs(a.G - b.G) < 1e-4 and math.abs(a.B - b.B) < 1e-4
end

describe("DamageTag", function()
	it("turns from white to yellow, orange and red, one colour per punch", function()
		expect(same(DamageTag.color(0, 33), WHITE)).toBe(true)
		expect(same(DamageTag.color(33, 33), YELLOW)).toBe(true)
		expect(same(DamageTag.color(66, 33), ORANGE)).toBe(true)
		expect(same(DamageTag.color(99, 33), RED)).toBe(true)
	end)

	it("blends between two punches", function()
		expect(same(DamageTag.color(49.5, 33), YELLOW:Lerp(ORANGE, 0.5))).toBe(true)
		expect(same(DamageTag.color(11, 33), WHITE:Lerp(YELLOW, 1 / 3))).toBe(true)
	end)

	it("stays red beyond three punches", function()
		expect(same(DamageTag.color(150, 33), RED)).toBe(true)
		expect(same(DamageTag.color(math.huge, 33), RED)).toBe(true)
	end)

	it("follows the damage per punch when it is tuned", function()
		expect(same(DamageTag.color(25, 25), YELLOW)).toBe(true)
		expect(same(DamageTag.color(75, 25), RED)).toBe(true)
	end)

	it("stays white for no damage or numbers that make no sense", function()
		expect(same(DamageTag.color(-5, 33), WHITE)).toBe(true)
		expect(same(DamageTag.color(0 / 0, 33), WHITE)).toBe(true)
		expect(same(DamageTag.color(50, 0), WHITE)).toBe(true)
	end)
end)
