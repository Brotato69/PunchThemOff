--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boxes = require(script.Parent.Boxes)
local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Boxes", function()
	it("shows the design's odds: Common 60%, Rare 28%, Epic 10% and Legendary 2%", function()
		local shown: { string } = {}
		for _, chance in Boxes.chances() do
			table.insert(shown, `{chance.rarity} {chance.percent}`)
		end
		expect(shown).toEqual({ "Common 60", "Rare 28", "Epic 10", "Legendary 2" })
	end)

	it("only holds items from the coin shop: never a Battle Pass, Robux, milestone or free item", function()
		local total = 0
		for _, rarity: Catalogue.Rarity in Catalogue.RARITIES do
			for _, item in Boxes.pool(rarity) do
				expect(item.source).toBe("Shop")
				expect(item.rarity).toBe(rarity)
				total += 1
			end
		end
		expect(total).toBe(12)
	end)

	it("draws rarities by the odds", function()
		local random = Random.new(7)
		local drawn: { [string]: number } = { Common = 0, Rare = 0, Epic = 0, Legendary = 0 }
		local rolls = 20000
		for _ = 1, rolls do
			local rarity = Boxes.rollRarity(random) :: Catalogue.Rarity
			drawn[rarity] += 1
		end
		local function near(rarity: string, percent: number)
			expect(math.abs(drawn[rarity] / rolls * 100 - percent) < 1.5).toBe(true)
		end
		near("Common", 60)
		near("Rare", 28)
		near("Epic", 10)
		near("Legendary", 2)
	end)

	it("gives a new item, or half its price in coins when the player already has it", function()
		local mine: Cosmetics.Wallet = { coins = 0, locker = Cosmetics.newLocker() }
		local opened = Boxes.open(mine, Random.new(3)) :: Boxes.Opened
		expect(opened.coins).toBe(0)
		expect(mine.locker.owned[opened.item]).toBe(true)
		expect(mine.locker.unseen[opened.item]).toBe(true)

		-- Someone who owns everything in the shop gets coins.
		for _, item in Catalogue.all() do
			if Catalogue.price(item) ~= nil then
				Cosmetics.grant(mine.locker, item.id)
			end
		end
		local again = Boxes.open(mine, Random.new(3)) :: Boxes.Opened
		local item = Catalogue.item(again.item) :: Catalogue.Item
		expect(again.coins).toBe(math.floor((Catalogue.price(item) :: number) / 2))
		expect(mine.coins).toBe(again.coins)
	end)
end)
