--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local HitLog = require(script.Parent.HitLog)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Replay credit", function()
	it("uses a short window without changing match credit", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10)
		expect(log.recentPunchFor(1, 11, 1.65)).toBe(2)
		expect(log.recentPunchFor(1, 12, 1.65)).toBeNil()
		expect(log.creditFor(1, 12)).toBe(2)
	end)

	it("does not replay a clash even if the same person punched earlier", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10)
		log.record(1, 2, 10.5, true)
		expect(log.recentPunchFor(1, 11, 1.65)).toBeNil()
		expect(log.creditFor(1, 11)).toBe(2)
	end)

	it("accepts a later real hit and forgets the old round", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10, true)
		log.record(1, 3, 10.5)
		expect(log.recentPunchFor(1, 11, 1.65)).toBe(3)
		log.clear()
		expect(log.recentPunchFor(1, 11, 1.65)).toBeNil()
	end)

	it("does not replay a hit in the future or a victim hitting itself", function()
		local log = HitLog.new(6)
		log.record(1, 2, 10)
		expect(log.recentPunchFor(1, 9.5, 1.65)).toBeNil()
		log.record(1, 1, 10)
		expect(log.recentPunchFor(1, 11, 1.65)).toBeNil()
	end)
end)
