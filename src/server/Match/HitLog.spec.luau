--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local HitLog = require(script.Parent.HitLog)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("HitLog", function()
	it("credits the last player who hit the one who fell, within the credit window", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10)
		expect(log.creditFor(1, 15.9)).toBe(2)
		expect(log.creditFor(1, 16.5)).toBeNil()
		expect(log.creditFor(3, 11)).toBeNil()
	end)

	it("gives a player who falls soon after a glove clash to the one whose glove met theirs", function()
		local log = HitLog.new(6)
		-- Players 1 and 2 clashed at 10 s: the game counts each as touched by the other.
		log.record(1, 2, 10)
		log.record(2, 1, 10)
		expect(log.creditFor(1, 12)).toBe(2)
		expect(log.creditFor(2, 12)).toBe(1)
	end)

	it("lets a later hit by another player take the credit over", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10)
		log.record(1, 3, 12)
		expect(log.creditFor(1, 13)).toBe(3)
	end)

	it("forgets every hit when a new match starts", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10)
		log.clear()
		expect(log.creditFor(1, 11)).toBeNil()
	end)
end)
