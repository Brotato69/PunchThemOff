--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local MissingBodies = require(script.Parent.MissingBodies)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("MissingBodies", function()
	it("says nothing about a fighter who has a body", function()
		local missing = MissingBodies.new(2)
		expect(missing.check(1, true, 100)).toBe(nil)
		expect(missing.check(1, true, 200)).toBe(nil)
	end)

	it("says since when a body is gone, once that is long enough", function()
		local missing = MissingBodies.new(2)
		expect(missing.check(1, false, 100)).toBe(nil)
		expect(missing.check(1, false, 101.9)).toBe(nil)
		expect(missing.check(1, false, 102)).toBe(100)
		expect(missing.check(1, false, 103)).toBe(100)
	end)

	it("starts again when the body came back in between", function()
		local missing = MissingBodies.new(2)
		missing.check(1, false, 100)
		missing.check(1, true, 101)
		expect(missing.check(1, false, 102)).toBe(nil)
		expect(missing.check(1, false, 103.9)).toBe(nil)
		expect(missing.check(1, false, 104)).toBe(102)
	end)

	it("keeps fighters apart", function()
		local missing = MissingBodies.new(2)
		missing.check(1, false, 100)
		missing.check(2, false, 101)
		expect(missing.check(1, false, 102)).toBe(100)
		expect(missing.check(2, false, 102)).toBe(nil)
	end)
end)
