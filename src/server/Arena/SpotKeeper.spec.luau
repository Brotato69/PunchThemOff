--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local SpotKeeper = require(script.Parent.SpotKeeper)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("SpotKeeper", function()
	it("puts the second player opposite the first", function()
		expect(SpotKeeper.preferenceOrder(8)).toEqual({ 1, 5, 3, 7, 2, 4, 6, 8 })
	end)

	it("gives each player their own spot, and the same one when asked again", function()
		local keeper = SpotKeeper.new(8)
		expect(keeper.take(10)).toBe(1)
		expect(keeper.take(20)).toBe(5)
		expect(keeper.take(10)).toBe(1)
	end)

	it("hands a released spot to the next player", function()
		local keeper = SpotKeeper.new(8)
		keeper.take(10)
		keeper.take(20)
		keeper.release(10)
		expect(keeper.take(30)).toBe(1)
	end)

	it("runs out when every spot is taken", function()
		local keeper = SpotKeeper.new(8)
		for userId = 1, 8 do
			expect(keeper.take(userId)).never.toBeNil()
		end
		expect(keeper.take(99)).toBeNil()
	end)
end)
