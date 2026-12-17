--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Credit = require(script.Parent.Credit)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Credit", function()
	it("goes to the last player who hit the one who fell", function()
		expect(Credit.forFall({ by = 7, at = 10 }, 3, 12, 6)).toBe(7)
	end)

	it("goes to nobody when the hit was too long ago", function()
		expect(Credit.forFall({ by = 7, at = 10 }, 3, 16.5, 6)).toBeNil()
	end)

	it("goes to nobody when nobody hit them, or for walking off by themselves", function()
		expect(Credit.forFall(nil, 3, 12, 6)).toBeNil()
		expect(Credit.forFall({ by = 3, at = 11 }, 3, 12, 6)).toBeNil()
	end)
end)
