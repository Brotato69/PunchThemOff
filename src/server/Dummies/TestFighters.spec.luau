--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local TestFighters = require(script.Parent.TestFighters)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("TestFighters", function()
	it("gives every test fighter an id and a name of its own", function()
		local fighters = TestFighters.new(3)
		local ids = fighters.ids()
		expect(#ids).toBe(3)
		for index, id in ids do
			expect(fighters.isTestFighter(id)).toBe(true)
			expect(fighters.nameOf(id)).toBe(`Test Fighter {index}`)
		end
		expect(ids[1]).never.toBe(ids[2])
		expect(ids[2]).never.toBe(ids[3])
	end)

	it("never takes the id of a real player, or of a player that Studio simulates", function()
		local fighters = TestFighters.new(7)
		for id = -20, 20 do
			expect(fighters.isTestFighter(id)).toBe(false)
		end
	end)
end)
