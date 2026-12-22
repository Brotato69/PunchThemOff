--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(script.Parent.BattlePass)
local Cosmetics = require(script.Parent.Cosmetics)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Seasons = require(script.Parent.Seasons)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SEASON = Seasons.get(1) :: Seasons.Season

local function wallet(): Cosmetics.Wallet
	return { coins = 0, locker = Cosmetics.newLocker() }
end

-- The tracks and tiers of rewards, as "Free 1", "Premium 1", ...
local function names(given: { BattlePass.Given }): { string }
	local list: { string } = {}
	for _, reward in given do
		table.insert(list, `{reward.track} {reward.tier}`)
	end
	return list
end

describe("BattlePass", function()
	it("costs 350 XP a tier, up to tier 30", function()
		expect(BattlePass.tierOf(0)).toBe(0)
		expect(BattlePass.tierOf(349)).toBe(0)
		expect(BattlePass.tierOf(350)).toBe(1)
		expect(BattlePass.tierOf(10499)).toBe(29)
		expect(BattlePass.tierOf(10500)).toBe(30)
		expect(BattlePass.tierOf(99999)).toBe(30)
		expect(BattlePass.maxXp()).toBe(10500)
		expect({ BattlePass.intoTier(400) }).toEqual({ 50, 350 })
		expect({ BattlePass.intoTier(10500) }).toEqual({ 350, 350 })
	end)

	it("stops counting XP at the last tier", function()
		local pass = BattlePass.new(1)
		expect(BattlePass.addXp(pass, 10000)).toBe(10000)
		expect(BattlePass.addXp(pass, 800)).toBe(500)
		expect(pass.xp).toBe(10500)
		expect(BattlePass.addXp(pass, 50)).toBe(0)
		expect(BattlePass.addXp(pass, -20)).toBe(0)
	end)

	it("gives the free track's rewards as tiers are reached, each once", function()
		local pass, mine = BattlePass.new(1), wallet()
		BattlePass.addXp(pass, 2 * 350)
		expect(BattlePass.giveDue(pass, SEASON, mine)).toEqual({
			{ track = "Free", tier = 1, coins = 50 },
			{ track = "Free", tier = 2, coins = 50 },
		})
		expect(BattlePass.giveDue(pass, SEASON, mine)).toEqual({})
		BattlePass.addXp(pass, 3 * 350)
		local given = BattlePass.giveDue(pass, SEASON, mine)
		expect(names(given)).toEqual({ "Free 3", "Free 4", "Free 5" })
		expect(given[3]).toEqual({ track = "Free", tier = 5, item = "glove_coconut", coins = 0 })
		expect(mine.locker.owned.glove_coconut).toBe(true)
		expect(mine.locker.unseen.glove_coconut).toBe(true)
		expect(mine.coins).toBe(4 * 50)
		-- Nothing from the premium track without premium.
		expect(mine.locker.owned.glove_shark).toBeNil()
	end)

	it("gives premium's tier-1 reward at once, and every premium reward reached when bought late", function()
		local early = BattlePass.new(1)
		expect(BattlePass.unlockPremium(early)).toBe(true)
		expect(BattlePass.unlockPremium(early)).toBe(false)
		expect(BattlePass.giveDue(early, SEASON, wallet())).toEqual({
			{ track = "Premium", tier = 1, item = "glove_shark", coins = 0 },
		})

		local late, mine = BattlePass.new(1), wallet()
		BattlePass.addXp(late, 4 * 350)
		expect(names(BattlePass.giveDue(late, SEASON, mine))).toEqual({ "Free 1", "Free 2", "Free 3", "Free 4" })
		BattlePass.unlockPremium(late)
		expect(names(BattlePass.giveDue(late, SEASON, mine))).toEqual({
			"Premium 1",
			"Premium 2",
			"Premium 3",
			"Premium 4",
		})
		-- From then on both tracks are given together, tier by tier.
		BattlePass.addXp(late, 350)
		expect(names(BattlePass.giveDue(late, SEASON, mine))).toEqual({ "Free 5", "Premium 5" })
	end)

	it("turns a reward the player already has into half its rarity's shop price", function()
		local pass, mine = BattlePass.new(1), wallet()
		Cosmetics.grant(mine.locker, "glove_shark")
		BattlePass.unlockPremium(pass)
		expect(BattlePass.giveDue(pass, SEASON, mine)).toEqual({
			{ track = "Premium", tier = 1, item = "glove_shark", coins = 300 },
		})
		expect(mine.coins).toBe(300)
	end)

	it("gives the whole season: 9 free items, 15 premium items and coins on every other tier", function()
		local pass, mine = BattlePass.new(1), wallet()
		BattlePass.unlockPremium(pass)
		BattlePass.addXp(pass, BattlePass.maxXp())
		local given = BattlePass.giveDue(pass, SEASON, mine)
		local free, premium = 0, 0
		for _, reward in given do
			if reward.item ~= nil and reward.track == "Free" then
				free += 1
			elseif reward.item ~= nil then
				premium += 1
			end
		end
		expect(#given).toBe(60)
		expect(free).toBe(9)
		expect(premium).toBe(15)
		expect(mine.coins).toBe(21 * 50 + 15 * 100)
		expect(pass.freeGiven).toBe(30)
		expect(pass.premiumGiven).toBe(30)
	end)

	it("starts again at tier 0 without premium in a new season", function()
		local pass = BattlePass.new(1)
		pass.xp = 5000
		pass.premium = true
		pass.freeGiven = 14
		expect(BattlePass.refresh(pass, 1)).toBe(false)
		expect(pass.xp).toBe(5000)
		expect(BattlePass.refresh(pass, 2)).toBe(true)
		expect(pass).toEqual(BattlePass.new(2))
	end)

	it("starts again when the season's dates were moved, even if its number is the same", function()
		local pass = BattlePass.new(1)
		pass.xp = 5000
		pass.premium = true
		-- Progress made while the first season had other dates (testing the published game before launch).
		pass.startsAt -= 7 * 24 * 60 * 60
		expect(BattlePass.current(pass, 1)).toEqual(BattlePass.new(1))
		expect(BattlePass.refresh(pass, 1)).toBe(true)
		expect(pass).toEqual(BattlePass.new(1))
	end)

	it("repairs missing and damaged pass data", function()
		expect(BattlePass.repair(nil)).toEqual(BattlePass.new(0))
		expect(BattlePass.repair({ season = 1.5, xp = 99999, premium = "yes", freeGiven = -2, seenTier = 0 / 0 })).toEqual({
			season = 1,
			startsAt = Seasons.startsAt(1),
			xp = 10500,
			premium = false,
			freeGiven = 0,
			premiumGiven = 0,
			seenTier = 0,
		})
	end)

	it("shows a fresh pass once a new season has started, without changing the saved one", function()
		local pass = BattlePass.new(1)
		BattlePass.addXp(pass, 1000)
		pass.premium = true
		expect(BattlePass.current(pass, 1)).toBe(pass)
		expect(BattlePass.current(pass, 2)).toEqual(BattlePass.new(2))
		expect(pass.season).toBe(1)
		expect(pass.xp).toBe(1000)
	end)

	it("knows when the player reached a tier they have not looked at yet", function()
		local pass = BattlePass.new(1)
		expect(BattlePass.hasNew(pass)).toBe(false)
		BattlePass.addXp(pass, 360)
		expect(BattlePass.hasNew(pass)).toBe(true)
		expect(BattlePass.markSeen(pass)).toBe(true)
		expect(BattlePass.hasNew(pass)).toBe(false)
		expect(BattlePass.markSeen(pass)).toBe(false)
	end)
end)
