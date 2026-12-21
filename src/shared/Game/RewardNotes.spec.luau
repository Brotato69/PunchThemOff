--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PlayerProfile = require(script.Parent.PlayerProfile)
local RewardNotes = require(script.Parent.RewardNotes)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function gains(): PlayerProfile.Gains
	return {
		quests = {},
		questCoins = 0,
		questXp = 0,
		setDone = false,
		season = 1,
		tierBefore = 0,
		tier = 0,
		passRewards = {},
		newTitles = {},
	}
end

-- A note's words as "headline / line".
local function words(note: RewardNotes.Note): string
	local headline, line = RewardNotes.text(note)
	return `{headline} / {line}`
end

describe("RewardNotes", function()
	it("says nothing for a match that gave nothing on top of its payout", function()
		expect(RewardNotes.fromGains(gains(), 0)).toEqual({})
	end)

	it("announces quests, the weekly box, the tier, its rewards and titles, in that order", function()
		local earned = gains()
		earned.quests = { "daily_win", "weekly_win" }
		earned.setDone = true
		earned.tierBefore = 4
		earned.tier = 5
		earned.passRewards = {
			{ track = "Free", tier = 5, item = "glove_coconut", coins = 0 },
			{ track = "Premium", tier = 5, item = "spring_shell", coins = 750 },
			{ track = "Premium", tier = 4, coins = 100 },
		}
		earned.newTitles = { "title_quests1" }
		local said: { string } = {}
		for _, note in RewardNotes.fromGains(earned, 2) do
			table.insert(said, words(note))
		end
		expect(said).toEqual({
			"Quest done! / Win a match   +75 coins  +25 XP",
			"Quest done! / Win 5 matches   +500 coins  +100 XP",
			"Weekly quests done! / You earned a box: open it in Quests",
			"Battle Pass tier 5! / Your rewards are in the Locker",
			"Tier 5 Free: Coconut Crusher / New in your Locker",
			"Tier 5 Premium: Seashell Swirl / You already had it: +750 coins",
			"Tier 4 Premium / +100 coins",
			"New title! / Go-Getter",
		})
	end)

	it("words every quest as its row says it", function()
		local said: { string } = {}
		for _, list in { Config.quests.daily, Config.quests.weekly } do
			for _, quest in list do
				table.insert(said, RewardNotes.questText(quest))
			end
		end
		expect(said).toEqual({
			"Play 3 matches",
			"Knock off 5 players",
			"Win a match",
			"Play 25 matches",
			"Knock off 40 players",
			"Win 5 matches",
		})
	end)

	it("makes one pop-up per note, with the coins of every coin tier together in one", function()
		local notes: { RewardNotes.Note } = {
			{ kind = "Tier", id = "", count = 4, coins = 0, xp = 0, premium = false },
			{ kind = "PassCoins", id = "", count = 1, coins = 50, xp = 0, premium = false },
			{ kind = "PassCoins", id = "", count = 1, coins = 100, xp = 0, premium = true },
			{ kind = "PassItem", id = "spring_seaweed", count = 3, coins = 0, xp = 0, premium = true },
			{ kind = "PassCoins", id = "", count = 4, coins = 50, xp = 0, premium = false },
			{ kind = "Title", id = "title_beach", count = 0, coins = 0, xp = 0, premium = false },
		}
		local said: { string } = {}
		for _, toast in RewardNotes.toasts(notes) do
			table.insert(said, `{toast.kind} {toast.tier}: {toast.headline} / {toast.line} [{toast.item or ""}]`)
		end
		expect(said).toEqual({
			"Tier 4: Battle Pass tier 4! / Your rewards are in the Locker []",
			"PassCoins 4: Battle Pass coins / +200 coins from tiers 1 and 4 []",
			"PassItem 3: Tier 3 Premium: Seaweed Twist / New in your Locker [spring_seaweed]",
			"Title 0: New title! / Beach Brawler [title_beach]",
		})
		local one: { RewardNotes.Note } =
			{ { kind = "PassCoins", id = "", count = 2, coins = 100, xp = 0, premium = true } }
		expect(RewardNotes.toasts(one)[1].line).toBe("+100 coins from tier 2")
		local three: { RewardNotes.Note } = {
			{ kind = "PassCoins", id = "", count = 2, coins = 50, xp = 0, premium = false },
			{ kind = "PassCoins", id = "", count = 3, coins = 50, xp = 0, premium = false },
			{ kind = "PassCoins", id = "", count = 4, coins = 100, xp = 0, premium = true },
		}
		expect(RewardNotes.toasts(three)[1].line).toBe("+200 coins from 3 tiers")
	end)

	it("writes coins and XP with thousands separators, leaving out what is zero", function()
		expect(RewardNotes.amounts(1500, 60)).toBe("+1,500 coins  +60 XP")
		expect(RewardNotes.amounts(0, 15)).toBe("+15 XP")
		expect(RewardNotes.amounts(30, 0)).toBe("+30 coins")
		expect(RewardNotes.amounts(0, 0)).toBe("")
	end)

	it("announces what a Robux purchase gave", function()
		local function paid(
			product: { id: string, coins: number, boostSeconds: number, premiumSeason: number }
		): PlayerProfile.Paid
			return {
				product = product,
				coins = product.coins,
				boostSeconds = product.boostSeconds,
				premium = false,
				premiumRewards = {},
				premiumInstead = false,
				hadPremium = false,
				balance = 0,
			}
		end
		local coins =
			RewardNotes.fromPaid(paid({ id = "coins_3000", coins = 3000, boostSeconds = 0, premiumSeason = 0 }))
		expect(#coins).toBe(1)
		expect(words(coins[1])).toBe("Thank you! / +3,000 coins")
		local boost = RewardNotes.fromPaid(paid({ id = "boost", coins = 0, boostSeconds = 3600, premiumSeason = 0 }))
		expect(#boost).toBe(1)
		expect(words(boost[1])).toBe("2x coins! / +1 hour of 2x coins from matches")

		local premium = paid({ id = "premium_1", coins = 0, boostSeconds = 0, premiumSeason = 1 })
		premium.premium = true
		premium.premiumRewards = { { track = "Premium", tier = 1, item = "glove_shark", coins = 0 } }
		local unlocked = RewardNotes.fromPaid(premium)
		expect(#unlocked).toBe(2)
		expect(words(unlocked[1])).toBe("Premium pass unlocked! / Every premium reward you reached is yours")
		expect(words(unlocked[2])).toBe("Tier 1 Premium: Shark Bite / New in your Locker")

		local instead = paid({ id = "premium_1", coins = 0, boostSeconds = 0, premiumSeason = 1 })
		instead.premiumInstead = true
		instead.hadPremium = true
		instead.coins = 5000
		expect(words(RewardNotes.fromPaid(instead)[1])).toBe("Premium pass / You already had it, so: +5,000 coins")
		instead.hadPremium = false
		expect(words(RewardNotes.fromPaid(instead)[1])).toBe("Premium pass / That season is over, so: +5,000 coins")

		local item = RewardNotes.boughtItem("glove_galaxy")
		expect(words(item)).toBe("Galaxy Glove / New in your Locker")
		expect(RewardNotes.toasts({ item })[1].item).toBe("glove_galaxy")
	end)
end)
