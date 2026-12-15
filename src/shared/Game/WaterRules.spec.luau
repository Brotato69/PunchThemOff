--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local WaterRules = require(script.Parent.WaterRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("WaterRules", function()
	it("finds the feet below the body and the legs", function()
		expect(WaterRules.feetHeight(10, 2, 2)).toBe(7)
	end)

	it("counts feet on the surface as touching the water", function()
		expect(WaterRules.touches(12, 12)).toBe(true)
		expect(WaterRules.touches(11, 12)).toBe(true)
	end)

	it("does not count feet above the water", function()
		expect(WaterRules.touches(12.5, 12)).toBe(false)
	end)
end)
