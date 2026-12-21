--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ProgressText = require(script.Parent.ProgressText)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("ProgressText", function()
	it("shows the box odds", function()
		expect(ProgressText.odds()).toBe("Common 60%   Rare 28%   Epic 10%   Legendary 2%")
		expect(ProgressText.percent(2.5)).toBe("2.5%")
		expect(ProgressText.percent(33.333)).toBe("33.3%")
		expect(ProgressText.percent(100)).toBe("100%")
	end)

	it("answers every way opening a box can go wrong", function()
		expect(ProgressText.afterOpen("NoBox")).toBe("No box to open yet: finish every weekly quest to earn one")
		expect(ProgressText.afterOpen("InMatch")).toBe("Boxes cannot be opened during a match")
		expect(ProgressText.afterOpen("TooFast")).toBe("Slow down a little")
		expect(ProgressText.afterOpen("Failed")).toBe("Something went wrong, please try again")
	end)

	it("says what was in a box", function()
		expect({ ProgressText.opened("glove_gold", 0) }).toEqual({ "Golden Knuckle", "New in your Locker" })
		expect({ ProgressText.opened("glove_gold", 2000) }).toEqual({ "Golden Knuckle", "Already yours: +2,000 coins" })
	end)

	it("shows progress, countdowns and the box's state", function()
		expect(ProgressText.progress(2, 5)).toBe("2/5")
		expect(ProgressText.progress(9, 5)).toBe("5/5")
		expect(ProgressText.newIn(3 * 3600 + 7 * 60)).toBe("New in 3h 7m")
		expect(ProgressText.seasonEnds(5 * 86400 + 3600)).toBe("Ends in 5d 1h")
		expect(ProgressText.boxStatus(2, 3, false)).toBe("Finish every weekly quest: 2/3")
		expect(ProgressText.boxStatus(3, 3, true)).toBe("This week's box is yours!")
		expect(ProgressText.openButton(2)).toBe("Open (2)")
		expect(ProgressText.openButton(0)).toBe("No box")
	end)

	it("shows the XP to the next tier, and when the season is complete", function()
		expect(ProgressText.tierXp(185, 350, 5, 30)).toBe("185 / 350 XP to tier 6")
		expect(ProgressText.tierXp(350, 350, 30, 30)).toBe("Season complete!")
	end)

	it("says what a tier's reward is, and what it takes", function()
		expect(ProgressText.reward("Premium", 15, "glove_lava", 0, true, true, 0)).toBe(
			"Tier 15 Premium: Lava Fist (Legendary), yours"
		)
		expect(ProgressText.reward("Premium", 15, "glove_lava", 0, false, false, 0)).toBe(
			"Tier 15 Premium: Lava Fist (Legendary), with the premium pass"
		)
		expect(ProgressText.reward("Free", 3, nil, 50, false, false, 1200)).toBe(
			"Tier 3 Free: 50 coins, 1,200 XP to go"
		)
	end)
end)
