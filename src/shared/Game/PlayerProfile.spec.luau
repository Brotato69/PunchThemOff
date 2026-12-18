--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PlayerProfile = require(script.Parent.PlayerProfile)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("PlayerProfile", function()
	it("starts a new player before the tutorial, with nothing counted and every switch on", function()
		expect(PlayerProfile.new()).toEqual({
			tutorialDone = false,
			wins = 0,
			knockOffs = 0,
			matchesPlayed = 0,
			parkBest = 0,
			screenShake = true,
			music = true,
			soundEffects = true,
		})
	end)

	it("repairs missing and damaged data", function()
		local data = { tutorialDone = "yes", wins = -3, knockOffs = 2.7, music = "off" } :: any
		PlayerProfile.repair(data)
		expect(data).toEqual({
			tutorialDone = false,
			wins = 0,
			knockOffs = 2,
			matchesPlayed = 0,
			parkBest = 0,
			screenShake = true,
			music = true,
			soundEffects = true,
		})
	end)

	it("keeps switches a player turned off when the data is repaired", function()
		local data = PlayerProfile.new()
		data.screenShake = false
		PlayerProfile.repair(data)
		expect(data.screenShake).toBe(false)
	end)

	it("turns each switch on and off, and says when it changed", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.setSetting(data, "ScreenShake", false)).toBe(true)
		expect(PlayerProfile.setSetting(data, "ScreenShake", false)).toBe(false)
		expect(PlayerProfile.setSetting(data, "Music", false)).toBe(true)
		expect(PlayerProfile.setSetting(data, "SoundEffects", false)).toBe(true)
		expect(data.screenShake).toBe(false)
		expect(data.music).toBe(false)
		expect(data.soundEffects).toBe(false)
		expect(PlayerProfile.setSetting(data, "Music", true)).toBe(true)
		local view = PlayerProfile.view(data)
		expect(view.screenShake).toBe(false)
		expect(view.music).toBe(true)
		expect(view.soundEffects).toBe(false)
		expect(#PlayerProfile.SETTINGS).toBe(3)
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

	it("keeps the best Punch Park score, and says when it was beaten", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.recordParkScore(data, 7)).toBe(true)
		expect(PlayerProfile.recordParkScore(data, 5)).toBe(false)
		expect(PlayerProfile.recordParkScore(data, 7)).toBe(false)
		expect(data.parkBest).toBe(7)
		expect(PlayerProfile.recordParkScore(data, 12.9)).toBe(true)
		expect(data.parkBest).toBe(12)
		-- Punch Park never counts toward the match stats.
		expect(data.matchesPlayed).toBe(0)
		expect(data.wins).toBe(0)
	end)

	it("sends each player's view under a name of their own", function()
		expect(PlayerProfile.syncKey(42)).toBe("profile_42")
	end)
end)
