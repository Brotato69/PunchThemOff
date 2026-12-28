--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Payout = require(script.Parent.Payout)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The design's first numbers, with the same coins and XP for taking part.
local SETTINGS = {
	takingPart = 5,
	takingPartXp = 5,
	aliveCoins = 5,
	aliveSeconds = 10,
	knockOff = 10,
	placement = { 40, 20, 10 },
	firstMatch = 50,
	firstOfDay = 25,
	friendBonusPercent = 5,
}

-- A fighter who took part, lasted 47 s, knocked off two players and won, with no bonuses.
local function winner(): Payout.Facts
	return {
		tookPart = true,
		secondsAlive = 47.6,
		knockOffs = 2,
		place = 1,
		drew = false,
		firstMatch = false,
		firstOfDay = false,
		friend = false,
	}
end

local function total(payout: Payout.Payout): number
	local sum = 0
	for _, line in payout.lines do
		sum += line.coins
	end
	return sum
end

describe("Payout.build", function()
	it("pays for taking part, every 10 seconds alive, each knock-off and the place, all as XP too", function()
		local payout = Payout.build(winner(), SETTINGS)
		expect(payout.lines).toEqual({
			{ kind = "TakingPart", count = 0, coins = 5 },
			{ kind = "Alive", count = 47, coins = 20 },
			{ kind = "KnockOffs", count = 2, coins = 20 },
			{ kind = "Place", count = 1, coins = 40 },
		})
		expect(payout.coins).toBe(85)
		expect(payout.xp).toBe(85)
	end)

	it("pays 15 coins but only 5 XP for just taking part, with the game's own numbers", function()
		local facts = winner()
		facts.place = 8
		facts.secondsAlive = 0
		facts.knockOffs = 0
		local payout = Payout.build(facts, Config.rewards)
		expect(payout.coins).toBe(15)
		expect(payout.xp).toBe(5)
		expect(total(payout)).toBe(payout.coins)
	end)

	it("only pays for whole blocks of 10 seconds", function()
		local facts = winner()
		facts.secondsAlive = 9.99
		expect(Payout.build(facts, SETTINGS).coins).toBe(65)
		facts.secondsAlive = 10
		expect(Payout.build(facts, SETTINGS).coins).toBe(70)
	end)

	it("pays nothing for taking part to a fighter who neither walked nor punched", function()
		local facts = winner()
		facts.tookPart = false
		local payout = Payout.build(facts, SETTINGS)
		expect(payout.lines[1].kind).toBe("Alive")
		expect(payout.coins).toBe(80)
	end)

	it("pays the place bonus to the top three only", function()
		local facts = winner()
		facts.knockOffs = 0
		facts.secondsAlive = 0
		facts.tookPart = false
		local paid: { number } = {}
		for place = 1, 5 do
			facts.place = place
			table.insert(paid, Payout.build(facts, SETTINGS).coins)
		end
		expect(paid).toEqual({ 40, 20, 10, 0, 0 })
		facts.place = 4
		expect(Payout.build(facts, SETTINGS).lines).toEqual({})
	end)

	it("gives everyone who drew the second-place bonus", function()
		local facts = winner()
		facts.drew = true
		local payout = Payout.build(facts, SETTINGS)
		expect(payout.lines[4]).toEqual({ kind = "Draw", count = 0, coins = 20 })
		expect(payout.xp).toBe(65)
	end)

	it("adds the first-match and first-of-the-day bonuses to the coins but not to the XP", function()
		local facts = winner()
		facts.firstMatch = true
		facts.firstOfDay = true
		local payout = Payout.build(facts, SETTINGS)
		expect(payout.lines[5]).toEqual({ kind = "FirstMatch", count = 0, coins = 50 })
		expect(payout.lines[6]).toEqual({ kind = "FirstOfDay", count = 0, coins = 25 })
		expect(payout.coins).toBe(160)
		expect(payout.xp).toBe(85)
	end)

	it("adds 5% for a friend in the server on top of everything, rounded down, as coins only", function()
		local facts = winner()
		facts.firstOfDay = true
		facts.friend = true
		local payout = Payout.build(facts, SETTINGS)
		-- 5% of 110 is 5.5.
		expect(payout.lines[#payout.lines]).toEqual({ kind = "Friend", count = 5, coins = 5 })
		expect(payout.coins).toBe(115)
		expect(payout.xp).toBe(85)
	end)

	it("lets a boost multiply the coins, with the friend bonus on top, and leaves the XP alone", function()
		local facts = winner()
		facts.friend = true
		facts.boost = 2
		local payout = Payout.build(facts, SETTINGS)
		expect(payout.lines[5]).toEqual({ kind = "Boost", count = 2, coins = 85 })
		-- 5% of 170 is 8.5.
		expect(payout.lines[6]).toEqual({ kind = "Friend", count = 5, coins = 8 })
		expect(payout.coins).toBe(178)
		expect(payout.xp).toBe(85)
	end)

	it("always adds up to its total, line by line", function()
		local facts = winner()
		facts.firstMatch = true
		facts.firstOfDay = true
		facts.friend = true
		facts.secondsAlive = 123.4
		facts.knockOffs = 3
		local payout = Payout.build(facts, SETTINGS)
		expect(total(payout)).toBe(payout.coins)
	end)

	it("counts broken numbers as nothing", function()
		local facts = winner()
		facts.secondsAlive = 0 / 0
		facts.knockOffs = -2
		expect(Payout.build(facts, SETTINGS).coins).toBe(45)
	end)
end)

describe("Payout words", function()
	it("names every line", function()
		local function label(kind: Payout.LineKind, count: number): string
			return Payout.label({ kind = kind, count = count, coins = 1 })
		end
		expect(label("TakingPart", 0)).toBe("Taking part")
		expect(label("Alive", 47)).toBe("Alive for 47 s")
		expect(label("KnockOffs", 1)).toBe("1 knock-off")
		expect(label("KnockOffs", 3)).toBe("3 knock-offs")
		expect(label("Place", 1)).toBe("1st place")
		expect(label("Place", 2)).toBe("2nd place")
		expect(label("Place", 3)).toBe("3rd place")
		expect(label("Draw", 0)).toBe("Draw")
		expect(label("FirstMatch", 0)).toBe("First match ever")
		expect(label("FirstOfDay", 0)).toBe("First match today")
		expect(label("Boost", 2)).toBe("2x coin boost")
		expect(label("Friend", 5)).toBe("Friend bonus (5%)")
	end)

	it("writes places the English way", function()
		local words: { string } = {}
		for _, place in { 1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 101, 111 } do
			table.insert(words, Payout.ordinal(place))
		end
		expect(words).toEqual({
			"1st",
			"2nd",
			"3rd",
			"4th",
			"11th",
			"12th",
			"13th",
			"21st",
			"22nd",
			"23rd",
			"101st",
			"111th",
		})
	end)
end)
