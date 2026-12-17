--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Eligibility = require(script.Parent.Eligibility)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function player(userId: number, overrides: { [string]: any }?): Eligibility.Candidate
	local candidate: Eligibility.Candidate = { userId = userId, arrived = true, hasLivingCharacter = true, afk = false }
	if overrides ~= nil then
		for key, value in overrides do
			(candidate :: any)[key] = value
		end
	end
	return candidate
end

describe("Eligibility", function()
	it("lets players in who arrived, are alive and are not AFK", function()
		expect(Eligibility.userIds({ player(1), player(2) }, 8)).toEqual({ 1, 2 })
	end)

	it("leaves out players still loading, without a character, or AFK", function()
		local candidates = {
			player(1, { arrived = false }),
			player(2, { hasLivingCharacter = false }),
			player(3, { afk = true }),
			player(4),
		}
		expect(Eligibility.userIds(candidates, 8)).toEqual({ 4 })
	end)

	it("adds test dummies after the real players, up to the most a match holds", function()
		local candidates = { player(-1, { isDummy = true }), player(5), player(-2, { isDummy = true }) }
		expect(Eligibility.userIds(candidates, 2)).toEqual({ 5, -1 })
	end)

	it("never starts a match of test dummies alone", function()
		local candidates = { player(-1, { isDummy = true }), player(-2, { isDummy = true }) }
		expect(Eligibility.userIds(candidates, 8)).toEqual({})
	end)
end)
