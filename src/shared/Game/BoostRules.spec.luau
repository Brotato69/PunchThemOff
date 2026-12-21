--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BoostRules = require(script.Parent.BoostRules)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("BoostRules", function()
	it("doubles coins only while there is boost time left", function()
		expect(BoostRules.factor(3600, 2)).toBe(2)
		expect(BoostRules.factor(0.5, 2)).toBe(2)
		expect(BoostRules.factor(0, 2)).toBe(1)
		expect(BoostRules.factor(0 / 0, 2)).toBe(1)
	end)

	it("adds an hour for every boost bought, with no limit, and never raises the multiplier", function()
		local left = 0
		for _ = 1, 30 do
			left = BoostRules.add(left, 3600)
		end
		expect(left).toBe(30 * 3600)
		expect(BoostRules.factor(left, 2)).toBe(2)
		-- Time that went wrong somewhere counts as none.
		expect(BoostRules.add(0 / 0, 3600)).toBe(3600)
		expect(BoostRules.add(100, -50)).toBe(100)
	end)

	it("runs down while the player is in the game, and stops at 0", function()
		expect(BoostRules.tick(3600, 5)).toBe(3595)
		expect(BoostRules.tick(3, 5)).toBe(0)
		expect(BoostRules.tick(0, 5)).toBe(0)
		expect(BoostRules.tick(100, 0 / 0)).toBe(100)
	end)

	it("writes the time left for the badge, rounded up", function()
		expect(BoostRules.timeLeft(752)).toBe("12:32")
		expect(BoostRules.timeLeft(751.2)).toBe("12:32")
		expect(BoostRules.timeLeft(59)).toBe("0:59")
		expect(BoostRules.timeLeft(3600)).toBe("1:00:00")
		expect(BoostRules.timeLeft(5400)).toBe("1:30:00")
		expect(BoostRules.timeLeft(30 * 3600 + 61)).toBe("30:01:01")
		expect(BoostRules.timeLeft(0)).toBe("0:00")
		expect(BoostRules.timeLeft(-4)).toBe("0:00")
	end)

	it("says how long one boost lasts", function()
		expect(BoostRules.length(3600)).toBe("1 hour")
		expect(BoostRules.length(7200)).toBe("2 hours")
		expect(BoostRules.length(1800)).toBe("30 minutes")
		expect(BoostRules.length(60)).toBe("1 minute")
	end)
end)
