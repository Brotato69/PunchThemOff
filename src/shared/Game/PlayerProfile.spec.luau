--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PlayerProfile = require(script.Parent.PlayerProfile)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("PlayerProfile", function()
	it("starts a new player before the tutorial, with nothing counted", function()
		expect(PlayerProfile.new()).toEqual({ tutorialDone = false, wins = 0, knockOffs = 0, matchesPlayed = 0 })
	end)

	it("repairs missing and damaged data", function()
		local data = { tutorialDone = "yes", wins = -3, knockOffs = 2.7 } :: any
		PlayerProfile.repair(data)
		expect(data).toEqual({ tutorialDone = false, wins = 0, knockOffs = 2, matchesPlayed = 0 })
	end)

	it("finishes the tutorial only once", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.finishTutorial(data)).toBe(true)
		expect(PlayerProfile.finishTutorial(data)).toBe(false)
		expect(data.tutorialDone).toBe(true)
	end)

	it("counts matches, wins and knock-offs", function()
		local data = PlayerProfile.new()
		PlayerProfile.recordMatch(data, { won = true, knockOffs = 2 })
		PlayerProfile.recordMatch(data, { won = false, knockOffs = 0 })
		expect(data.matchesPlayed).toBe(2)
		expect(data.wins).toBe(1)
		expect(data.knockOffs).toBe(2)
	end)

	it("sends each player's view under a name of their own", function()
		expect(PlayerProfile.syncKey(42)).toBe("profile_42")
	end)
end)
