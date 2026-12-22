--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PunchTally = require(script.Parent.PunchTally)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("PunchTally", function()
	it("counts a punch that hit nobody as a miss", function()
		local tally = PunchTally.new()
		tally.thrown(1)
		expect(tally.totals(1)).toEqual({ thrown = 1, missed = 1, clashes = 0 })
	end)

	it("counts a punch that hit two players once, as no miss", function()
		local tally = PunchTally.new()
		tally.thrown(1)
		tally.landed(1)
		tally.landed(1)
		tally.thrown(1)
		expect(tally.totals(1)).toEqual({ thrown = 2, missed = 1, clashes = 0 })
	end)

	it("counts a punch that ended in a clash as a clash, not a miss", function()
		local tally = PunchTally.new()
		tally.thrown(1)
		tally.clashed(1)
		expect(tally.totals(1)).toEqual({ thrown = 1, missed = 0, clashes = 1 })
	end)

	it("counts a punch that hit someone and then clashed once, and still counts the clash", function()
		local tally = PunchTally.new()
		tally.thrown(1)
		tally.landed(1)
		tally.clashed(1)
		-- Measured in Studio on 22 Dec 2026: four punches, two of them hit someone, three clashed (one after its hit).
		tally.thrown(1)
		tally.landed(1)
		tally.thrown(1)
		tally.clashed(1)
		tally.thrown(1)
		tally.clashed(1)
		expect(tally.totals(1)).toEqual({ thrown = 4, missed = 0, clashes = 3 })
	end)

	it("never counts a hit or clash without a punch as one, so misses never go below nothing", function()
		local tally = PunchTally.new()
		tally.landed(1)
		tally.clashed(1)
		expect(tally.totals(1)).toEqual({ thrown = 0, missed = 0, clashes = 1 })
	end)

	it("keeps every player's punches apart", function()
		local tally = PunchTally.new()
		tally.thrown(1)
		tally.thrown(2)
		tally.landed(2)
		expect(tally.totals(1)).toEqual({ thrown = 1, missed = 1, clashes = 0 })
		expect(tally.totals(2)).toEqual({ thrown = 1, missed = 0, clashes = 0 })
		expect(tally.totals(3)).toEqual({ thrown = 0, missed = 0, clashes = 0 })
	end)

	it("starts again from nothing for a new match", function()
		local tally = PunchTally.new()
		tally.thrown(1)
		tally.clashed(1)
		tally.thrown(1)
		tally.clear()
		-- A hit that comes after the new match began belongs to no punch of it.
		tally.landed(1)
		expect(tally.totals(1)).toEqual({ thrown = 0, missed = 0, clashes = 0 })
	end)
end)
