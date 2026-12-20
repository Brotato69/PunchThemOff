--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(script.Parent.Cosmetics)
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
			coins = 0,
			xp = 0,
			lastMatchDay = 0,
			parkCoinsDay = 0,
			parkCoinsToday = 0,
			screenShake = true,
			music = true,
			soundEffects = true,
			locker = Cosmetics.newLocker(),
		})
	end)

	it("repairs missing and damaged data", function()
		local data =
			{ tutorialDone = "yes", wins = -3, knockOffs = 2.7, music = "off", coins = 0 / 0, xp = "lots" } :: any
		PlayerProfile.repair(data)
		expect(data).toEqual({
			tutorialDone = false,
			wins = 0,
			knockOffs = 2,
			matchesPlayed = 0,
			parkBest = 0,
			coins = 0,
			xp = 0,
			lastMatchDay = 0,
			parkCoinsDay = 0,
			parkCoinsToday = 0,
			screenShake = true,
			music = true,
			soundEffects = true,
			locker = Cosmetics.newLocker(),
		})
	end)

	it("keeps the cosmetics a player owns and wears when the data is repaired", function()
		local data = PlayerProfile.new()
		data.coins = 200
		expect(Cosmetics.buy(data, "glove_ocean")).toBe("Bought")
		expect(Cosmetics.equip(data.locker, "Glove", "glove_ocean")).toBe("Equipped")
		PlayerProfile.repair(data)
		expect(data.locker.owned.glove_ocean).toBe(true)
		expect(data.locker.equipped.Glove).toBe("glove_ocean")
		-- The screen gets a copy: changing the data afterwards does not change a view it already has.
		local view = PlayerProfile.view(data)
		data.locker.equipped.Glove = "glove_classic"
		expect(view.locker.equipped.Glove).toBe("glove_ocean")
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

	it("counts matches, wins, knock-offs and what they paid", function()
		local data = PlayerProfile.new()
		PlayerProfile.recordMatch(data, { won = true, knockOffs = 2, coins = 160, xp = 85, day = 20807 })
		PlayerProfile.recordMatch(data, { won = false, knockOffs = 0, coins = 15.9, xp = -4, day = 20808 })
		expect(data.matchesPlayed).toBe(2)
		expect(data.wins).toBe(1)
		expect(data.knockOffs).toBe(2)
		expect(data.coins).toBe(175)
		expect(data.xp).toBe(85)
		expect(data.lastMatchDay).toBe(20808)
		expect(PlayerProfile.totals(data)).toEqual({ coins = 175, xp = 85, matchesPlayed = 2, newTitles = {} })
		local view = PlayerProfile.view(data)
		expect(view.coins).toBe(175)
		expect(view.xp).toBe(85)
	end)

	it("gives a title when a match takes the player to its milestone, and only once", function()
		local data = PlayerProfile.new()
		data.wins = 9
		expect(PlayerProfile.recordMatch(data, { won = true, knockOffs = 0, coins = 0, xp = 0, day = 1 })).toEqual({
			"title_wins10",
		})
		expect(PlayerProfile.recordMatch(data, { won = true, knockOffs = 0, coins = 0, xp = 0, day = 1 })).toEqual({})
		expect(data.locker.owned.title_wins10).toBe(true)
		-- A title is not put on by itself: the player chooses it in the Locker.
		expect(data.locker.equipped.Title).toBe("")
	end)

	it("gives titles whose milestone was already reached when the data loads", function()
		local data = PlayerProfile.new()
		data.knockOffs = 120
		expect(PlayerProfile.unlockTitles(data)).toEqual({ "title_ko25", "title_ko100" })
		expect(PlayerProfile.unlockTitles(data)).toEqual({})
	end)

	it("pays the first-match bonus once ever, and the first-of-the-day bonus once a day", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.matchBonuses(data, 20807)).toEqual({ firstMatch = true, firstOfDay = true })
		PlayerProfile.recordMatch(data, { won = false, knockOffs = 0, coins = 80, xp = 5, day = 20807 })
		expect(PlayerProfile.matchBonuses(data, 20807)).toEqual({ firstMatch = false, firstOfDay = false })
		-- The next day (after midnight UTC).
		expect(PlayerProfile.matchBonuses(data, 20808)).toEqual({ firstMatch = false, firstOfDay = true })
	end)

	-- What one round paid, as "5", or "0 held back" when the daily limit of 50 held some back.
	local function payPark(data: PlayerProfile.Data, coins: number, day: number): string
		local paid, capped = PlayerProfile.payPark(data, coins, day, 50)
		return if capped then `{paid} held back` else tostring(paid)
	end

	it("pays Punch Park's coins up to the daily limit, and starts again the next day", function()
		local data = PlayerProfile.new()
		local paid: { string } = {}
		for _ = 1, 11 do
			table.insert(paid, payPark(data, 5, 20807))
		end
		expect(paid[1]).toBe("5")
		expect(paid[10]).toBe("5")
		-- The 11th full round of the day is held back by the limit.
		expect(paid[11]).toBe("0 held back")
		expect(data.coins).toBe(50)
		-- A round that earned nothing hits no limit.
		expect(payPark(data, 0, 20807)).toBe("0")
		-- The next day.
		expect(payPark(data, 4, 20808)).toBe("4")
		expect(data.coins).toBe(54)
		expect(data.parkCoinsToday).toBe(4)
	end)

	it("pays only what is left of the daily limit", function()
		local data = PlayerProfile.new()
		payPark(data, 48, 20807)
		expect(payPark(data, 5, 20807)).toBe("2 held back")
		expect(data.coins).toBe(50)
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
