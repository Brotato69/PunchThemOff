--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(script.Parent.BattlePass)
local Config = require(script.Parent.Parent.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Offers = require(script.Parent.Offers)
local PlayerProfile = require(script.Parent.PlayerProfile)
local Quests = require(script.Parent.Quests)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- A moment on `day` (Calendar.dayOf; 20807 is Sunday 20 December 2026), in its week, and in Battle Pass `season`
-- (0: no season, so the pass stays out of the way).
local function at(day: number, season: number?): PlayerProfile.Moment
	return { day = day, week = (day - 4) // 7, season = season or 0 }
end

-- A match that paid `coins` and `xp`, on `day`. The player did not take part unless `tookPart` says so, so quests stay
-- out of the way.
local function match(
	won: boolean,
	knockOffs: number,
	coins: number,
	xp: number,
	day: number,
	tookPart: boolean?,
	season: number?
): PlayerProfile.MatchResult
	return {
		won = won,
		knockOffs = knockOffs,
		coins = coins,
		xp = xp,
		tookPart = tookPart == true,
		at = at(day, season),
	}
end

describe("PlayerProfile", function()
	it("keeps the best scores of lobby games that are gone, apart from Punch-a-Pop's", function()
		local data = PlayerProfile.new()
		data.parkBest = 99
		data.splashShotBest = 20
		data.popUpPunchBest = 30
		data.gloveSurvivalBest = 50
		-- A first round of the new game is a new best, however high the scores in the old games were.
		expect(PlayerProfile.recordPopScore(data, 7)).toBe(true)
		PlayerProfile.repair(data)
		expect(data.punchAPopBest).toBe(7)
		expect(data.parkBest).toBe(99)
		expect(data.splashShotBest).toBe(20)
		expect(data.popUpPunchBest).toBe(30)
		expect(data.gloveSurvivalBest).toBe(50)
	end)

	it("starts a new player before the tutorial, with nothing counted and every switch on", function()
		expect(PlayerProfile.new()).toEqual({
			tutorialDone = false,
			wins = 0,
			knockOffs = 0,
			matchesPlayed = 0,
			punchAPopBest = 0,
			parkBest = 0,
			splashShotBest = 0,
			popUpPunchBest = 0,
			gloveSurvivalBest = 0,
			coins = 0,
			xp = 0,
			lastMatchDay = 0,
			parkCoinsDay = 0,
			parkCoinsToday = 0,
			screenShake = true,
			music = true,
			soundEffects = true,
			locker = Cosmetics.newLocker(),
			pass = BattlePass.new(0),
			quests = Quests.new(0, 0),
			boostSeconds = 0,
			receipts = {},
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
			punchAPopBest = 0,
			parkBest = 0,
			splashShotBest = 0,
			popUpPunchBest = 0,
			gloveSurvivalBest = 0,
			coins = 0,
			xp = 0,
			lastMatchDay = 0,
			parkCoinsDay = 0,
			parkCoinsToday = 0,
			screenShake = true,
			music = true,
			soundEffects = true,
			locker = Cosmetics.newLocker(),
			pass = BattlePass.new(0),
			quests = Quests.new(0, 0),
			boostSeconds = 0,
			receipts = {},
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
		local view = PlayerProfile.view(data, 0)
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
		local view = PlayerProfile.view(data, 0)
		expect(view.screenShake).toBe(false)
		expect(view.music).toBe(true)
		expect(view.soundEffects).toBe(false)
		expect(#PlayerProfile.SETTINGS).toBe(3)
	end)

	it("finishes the tutorial only once, and pays its 25 coins only then", function()
		local data = PlayerProfile.new()
		data.coins = 10
		expect(PlayerProfile.finishTutorial(data)).toBe(true)
		expect(data.coins).toBe(35)
		expect(PlayerProfile.finishTutorial(data)).toBe(false)
		expect(data.coins).toBe(35)
		expect(data.tutorialDone).toBe(true)
		-- A player who did the tutorial before it paid anything gets nothing afterwards.
		local returning = PlayerProfile.new()
		returning.tutorialDone = true
		expect(PlayerProfile.finishTutorial(returning)).toBe(false)
		expect(returning.coins).toBe(0)
	end)

	it("counts matches, wins, knock-offs and what they paid", function()
		local data = PlayerProfile.new()
		PlayerProfile.recordMatch(data, match(true, 2, 160, 85, 20807))
		local gains = PlayerProfile.recordMatch(data, match(false, 0, 15.9, -4, 20808))
		expect(data.matchesPlayed).toBe(2)
		expect(data.wins).toBe(1)
		expect(data.knockOffs).toBe(2)
		expect(data.coins).toBe(175)
		expect(data.xp).toBe(85)
		expect(data.lastMatchDay).toBe(20808)
		expect(PlayerProfile.totals(data, gains)).toEqual({
			coins = 175,
			xp = 85,
			matchesPlayed = 2,
			boxes = 0,
			gains = gains,
		})
		local view = PlayerProfile.view(data, 0)
		expect(view.coins).toBe(175)
		expect(view.xp).toBe(85)
	end)

	it("gives a title when a match takes the player to its milestone, and only once", function()
		local data = PlayerProfile.new()
		data.wins = 9
		expect(PlayerProfile.recordMatch(data, match(true, 0, 0, 0, 1)).newTitles).toEqual({ "title_wins10" })
		expect(PlayerProfile.recordMatch(data, match(true, 0, 0, 0, 1)).newTitles).toEqual({})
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
		PlayerProfile.recordMatch(data, match(false, 0, 80, 5, 20807))
		expect(PlayerProfile.matchBonuses(data, 20807)).toEqual({ firstMatch = false, firstOfDay = false })
		-- The next day (after midnight UTC).
		expect(PlayerProfile.matchBonuses(data, 20808)).toEqual({ firstMatch = false, firstOfDay = true })
	end)

	-- What the lobby paid, as "5", or "0 held back" when a daily limit of 50 held some back.
	local function payPark(data: PlayerProfile.Data, coins: number, day: number): string
		local paid, capped = PlayerProfile.payPark(data, coins, day, 50)
		return if capped then `{paid} held back` else tostring(paid)
	end

	it("pays the lobby's coins up to the daily limit, and starts again the next day", function()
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

	it("does not count the tutorial's coins for the lobby's daily limit", function()
		local data = PlayerProfile.new()
		payPark(data, 50, 20807)
		expect(PlayerProfile.finishTutorial(data)).toBe(true)
		expect(data.coins).toBe(75)
		expect(data.parkCoinsToday).toBe(50)
	end)

	it("keeps the best Punch-a-Pop score, and says when it was beaten", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.recordPopScore(data, 7)).toBe(true)
		expect(PlayerProfile.recordPopScore(data, 5)).toBe(false)
		expect(PlayerProfile.recordPopScore(data, 7)).toBe(false)
		expect(data.punchAPopBest).toBe(7)
		expect(PlayerProfile.recordPopScore(data, 12.9)).toBe(true)
		expect(data.punchAPopBest).toBe(12)
		expect(PlayerProfile.view(data, 0).punchAPopBest).toBe(12)
		-- The lobby never counts toward the match stats.
		expect(data.matchesPlayed).toBe(0)
		expect(data.wins).toBe(0)
	end)

	it("counts a match the player took part in for their quests, which pay their coins and XP at once", function()
		local data = PlayerProfile.new()
		local gains = PlayerProfile.recordMatch(data, match(true, 5, 100, 60, 20807, true))
		-- Knocking off 5 players and winning finish two daily quests; playing 3 matches is 1/3 done.
		expect(gains.quests).toEqual({ "daily_ko", "daily_win" })
		expect(gains.questCoins).toBe(125)
		expect(gains.questXp).toBe(40)
		expect(gains.setDone).toBe(false)
		expect(data.coins).toBe(225)
		expect(data.xp).toBe(100)
		expect(data.quests.progress.daily_play).toBe(1)
		expect(data.quests.progress.weekly_ko).toBe(5)
		-- Done quests pay once: the next match only moves the others on.
		expect(PlayerProfile.recordMatch(data, match(true, 5, 0, 0, 20807, true)).quests).toEqual({})
		expect(data.quests.progress.daily_play).toBe(2)
	end)

	it("counts a match the player did not take part in for no quest", function()
		local data = PlayerProfile.new()
		local gains = PlayerProfile.recordMatch(data, match(true, 5, 100, 60, 20807, false))
		expect(gains.quests).toEqual({})
		expect(data.quests.progress).toEqual({})
		-- It still counts as a match played and a win.
		expect(data.matchesPlayed).toBe(1)
		expect(data.wins).toBe(1)
	end)

	it("starts new daily quests every day and new weekly quests every week", function()
		local data = PlayerProfile.new()
		PlayerProfile.recordMatch(data, match(false, 2, 0, 0, 20807, true))
		expect(data.quests.progress.daily_ko).toBe(2)
		-- Monday: a new day and a new week.
		PlayerProfile.recordMatch(data, match(false, 1, 0, 0, 20808, true))
		expect(data.quests.progress.daily_ko).toBe(1)
		expect(data.quests.progress.weekly_ko).toBe(1)
		-- Tuesday: a new day in the same week.
		expect(PlayerProfile.refresh(data, at(20809))).toBe(true)
		expect(data.quests.progress.daily_ko).toBeNil()
		expect(data.quests.progress.weekly_ko).toBe(1)
		expect(PlayerProfile.refresh(data, at(20809))).toBe(false)
	end)

	it("fills the Battle Pass with the match's and the quests' XP, and gives each tier's reward", function()
		local data = PlayerProfile.new()
		data.pass = BattlePass.new(1)
		data.pass.xp = 340
		-- 20 XP from the match and 25 from winning (a daily quest): 385 XP is tier 1, whose free reward is 50 coins.
		local gains = PlayerProfile.recordMatch(data, match(true, 0, 30, 20, 20807, true, 1))
		expect(data.pass.xp).toBe(385)
		expect(gains.season).toBe(1)
		expect(gains.tierBefore).toBe(0)
		expect(gains.tier).toBe(1)
		expect(gains.passRewards).toEqual({ { track = "Free", tier = 1, coins = 50 } })
		expect(data.coins).toBe(30 + 75 + 50)
	end)

	it("starts the Battle Pass again in a new season, and counts no XP in a season without a pass", function()
		local data = PlayerProfile.new()
		data.pass = BattlePass.new(1)
		data.pass.xp = 4000
		data.pass.premium = true
		local gains = PlayerProfile.recordMatch(data, match(false, 0, 10, 10, 20850, false, 2))
		expect(data.pass).toEqual(BattlePass.new(2))
		expect(gains.season).toBe(2)
		expect(gains.tier).toBe(0)
		expect(gains.passRewards).toEqual({})
		-- The XP still counts for the player's total.
		expect(data.xp).toBe(10)
	end)

	it("gives premium's rewards for every tier reached when it is bought late, and only once", function()
		local data = PlayerProfile.new()
		data.pass = BattlePass.new(1)
		data.pass.xp = 3 * 350
		-- (The free track's rewards for those tiers were given as they were reached.)
		data.pass.freeGiven = 3
		local given: { any } = {
			{ track = "Premium", tier = 1, item = "glove_shark", coins = 0 },
			{ track = "Premium", tier = 2, coins = 100 },
			{ track = "Premium", tier = 3, item = "spring_seaweed", coins = 0 },
		}
		expect(PlayerProfile.unlockPremium(data, at(20807, 1))).toEqual(given)
		expect(data.locker.owned.glove_shark).toBe(true)
		expect(data.locker.unseen.glove_shark).toBe(true)
		expect(data.coins).toBe(100)
		expect(PlayerProfile.unlockPremium(data, at(20807, 1))).toBeNil()
		-- No premium in a season without a pass.
		local other = PlayerProfile.new()
		expect(PlayerProfile.unlockPremium(other, at(20850, 2))).toBeNil()
		expect(other.pass.premium).toBe(false)
	end)

	it("opens a box only when the player has one", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.openBox(data, Random.new(1))).toEqual({ coins = 0, boxes = 0 })
		data.quests.boxes = 2
		local result = PlayerProfile.openBox(data, Random.new(1))
		local opened = result.opened :: any
		expect(opened).never.toBeNil()
		expect(Cosmetics.owns(data.locker, opened.item)).toBe(true)
		expect(result.boxes).toBe(1)
		expect(data.quests.boxes).toBe(1)
	end)

	it("remembers the tier the player last saw in the Battle Pass", function()
		local data = PlayerProfile.new()
		data.pass = BattlePass.new(1)
		data.pass.xp = 700
		expect(BattlePass.hasNew(data.pass)).toBe(true)
		expect(PlayerProfile.markPassSeen(data)).toBe(true)
		expect(PlayerProfile.markPassSeen(data)).toBe(false)
		expect(BattlePass.hasNew(data.pass)).toBe(false)
	end)

	it("gives the quest-set titles by the weekly sets finished", function()
		local data = PlayerProfile.new()
		data.quests.sets = 5
		expect(PlayerProfile.milestones(data)).toEqual({ wins = 0, knockOffs = 0, questSets = 5 })
		expect(PlayerProfile.unlockTitles(data)).toEqual({ "title_quests1", "title_quests5" })
	end)

	it("gives the screen a copy of the pass and the quests", function()
		local data = PlayerProfile.new()
		data.quests.progress.daily_ko = 2
		local view = PlayerProfile.view(data, 0)
		data.quests.progress.daily_ko = 3
		data.pass.xp = 50
		expect(view.quests.progress.daily_ko).toBe(2)
		expect(view.pass.xp).toBe(0)
	end)

	it("knows the day, the week and the season of a moment", function()
		-- Sunday 20 December 2026, 12:00 UTC: in the week of Monday 14 December, when season 1 starts.
		expect(PlayerProfile.momentOf(20807 * 86400 + 43200)).toEqual({ day = 20807, week = 2971, season = 1 })
	end)

	it("pays a coin bundle once, however often Roblox reports the purchase", function()
		local data = PlayerProfile.new()
		data.coins = 20
		local bundle: Offers.Product = { id = "coins_1000", coins = 1000, boostSeconds = 0, premiumSeason = 0 }
		local paid = PlayerProfile.payReceipt(data, "purchase-1", bundle, at(20807, 1), Config.robux)
		expect(paid and paid.coins).toBe(1000)
		expect(paid and paid.balance).toBe(1020)
		expect(data.coins).toBe(1020)
		expect(PlayerProfile.hasReceipt(data, "purchase-1")).toBe(true)
		expect(PlayerProfile.payReceipt(data, "purchase-1", bundle, at(20807, 1), Config.robux)).toBeNil()
		expect(data.coins).toBe(1020)
		-- A boost adds coins only through matches: buying one gives no coins and no XP.
		expect(data.xp).toBe(0)
	end)

	it("remembers only the latest purchases", function()
		local data = PlayerProfile.new()
		local bundle: Offers.Product = { id = "coins_1000", coins = 1000, boostSeconds = 0, premiumSeason = 0 }
		local settings = table.clone(Config.robux)
		settings.receiptsKept = 3
		for number = 1, 5 do
			PlayerProfile.payReceipt(data, `purchase-{number}`, bundle, at(20807, 1), settings)
		end
		expect(data.receipts).toEqual({ "purchase-3", "purchase-4", "purchase-5" })
		expect(data.coins).toBe(5000)
	end)

	it("adds an hour of 2x coins for every boost bought, and runs it down while the player is in the game", function()
		local data = PlayerProfile.new()
		local boost: Offers.Product = { id = "boost", coins = 0, boostSeconds = 3600, premiumSeason = 0 }
		expect(PlayerProfile.boostFactor(data)).toBe(1)
		PlayerProfile.payReceipt(data, "a", boost, at(20807, 1), Config.robux)
		local paid = PlayerProfile.payReceipt(data, "b", boost, at(20807, 1), Config.robux)
		expect(paid and paid.boostSeconds).toBe(3600)
		expect(paid and paid.coins).toBe(0)
		expect(data.boostSeconds).toBe(7200)
		expect(PlayerProfile.boostFactor(data)).toBe(2)
		-- The screen sees when it runs out, in server time.
		expect(PlayerProfile.view(data, 1000).boostEndsAt).toBe(8200)
		expect(PlayerProfile.tickBoost(data, 7000)).toBe(false)
		expect(PlayerProfile.tickBoost(data, 300)).toBe(true)
		expect(data.boostSeconds).toBe(0)
		expect(PlayerProfile.boostFactor(data)).toBe(1)
		expect(PlayerProfile.tickBoost(data, 5)).toBe(false)
		expect(PlayerProfile.view(data, 1000).boostEndsAt).toBe(0)
	end)

	it("unlocks the premium pass of the season it was bought for, with every premium reward reached", function()
		local data = PlayerProfile.new()
		data.pass = BattlePass.new(1)
		data.pass.xp = 2 * 350
		data.pass.freeGiven = 2
		local premium: Offers.Product = { id = "premium_1", coins = 0, boostSeconds = 0, premiumSeason = 1 }
		local paid = PlayerProfile.payReceipt(data, "p1", premium, at(20807, 1), Config.robux)
		expect(paid and paid.premium).toBe(true)
		expect(paid and paid.premiumInstead).toBe(false)
		expect(paid and #paid.premiumRewards).toBe(2)
		expect(data.pass.premium).toBe(true)
		-- (Tier 2's premium reward is coins.)
		expect(paid and paid.coins).toBe(0)
		expect(paid and paid.balance).toBe(Config.pass.premiumCoins)
		expect(data.locker.owned.glove_shark).toBe(true)
	end)

	it("pays coins instead for a premium pass that cannot be unlocked, so no purchase is lost", function()
		local premium: Offers.Product = { id = "premium_1", coins = 0, boostSeconds = 0, premiumSeason = 1 }
		-- Bought twice: the second purchase pays coins.
		local data = PlayerProfile.new()
		data.pass = BattlePass.new(1)
		PlayerProfile.payReceipt(data, "p1", premium, at(20807, 1), Config.robux)
		local twice = PlayerProfile.payReceipt(data, "p2", premium, at(20807, 1), Config.robux)
		expect(twice and twice.premium).toBe(false)
		expect(twice and twice.premiumInstead).toBe(true)
		expect(twice and twice.hadPremium).toBe(true)
		expect(twice and twice.coins).toBe(Config.robux.premium.insteadCoins)
		-- Bought for season 1 but only counted in season 2 (a purchase Roblox reports late): coins too.
		local late = PlayerProfile.new()
		local paid = PlayerProfile.payReceipt(late, "p3", premium, at(20850, 2), Config.robux)
		expect(paid and paid.premiumInstead).toBe(true)
		expect(paid and paid.hadPremium).toBe(false)
		expect(late.coins).toBe(Config.robux.premium.insteadCoins)
		expect(late.pass.premium).toBe(false)
	end)

	it("gives an exclusive whose game pass the player owns, once", function()
		local data = PlayerProfile.new()
		expect(PlayerProfile.grantExclusive(data, "glove_galaxy")).toBe(true)
		expect(data.locker.owned.glove_galaxy).toBe(true)
		expect(data.locker.unseen.glove_galaxy).toBe(true)
		expect(PlayerProfile.grantExclusive(data, "glove_galaxy")).toBe(false)
		-- Only Robux-only items are given this way.
		expect(PlayerProfile.grantExclusive(data, "glove_ocean")).toBe(false)
		expect(data.locker.owned.glove_ocean).toBeNil()
	end)

	it("repairs boost time and purchases that went wrong", function()
		local data = PlayerProfile.new() :: any
		data.boostSeconds = 0 / 0
		data.receipts = { "a", 5, "b" } :: { any }
		PlayerProfile.repair(data)
		expect(data.boostSeconds).toBe(0)
		expect(data.receipts).toEqual({ "a", "b" })
		data.boostSeconds = 90.5
		PlayerProfile.repair(data)
		expect(data.boostSeconds).toBe(90.5)
	end)

	it("sends each player's view under a name of their own", function()
		expect(PlayerProfile.syncKey(42)).toBe("profile_42")
	end)
end)
