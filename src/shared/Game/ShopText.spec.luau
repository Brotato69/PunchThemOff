--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Catalogue)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ShopText = require(script.Parent.ShopText)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function item(id: string): Catalogue.Item
	local found = Catalogue.item(id)
	assert(found ~= nil, `{id} is in the catalogue`)
	return found
end

describe("ShopText", function()
	it("says what happened after pressing Buy", function()
		expect(ShopText.afterBuy("Bought")).toBe("Bought! You're using it now")
		expect(ShopText.afterBuy("TooPoor")).toBe("Not enough coins yet")
		expect(ShopText.afterBuy("InMatch")).toBe("The shop is closed during a match")
		expect(ShopText.afterBuy("TooFast")).toBe("Slow down a little")
		expect(ShopText.afterBuy("NotReady")).toBe("Your data is still loading, try again in a moment")
		expect(ShopText.afterBuy("Failed")).toBe("Something went wrong, please try again")
		expect(ShopText.afterBuy("Nonsense")).toBe("Something went wrong, please try again")
	end)

	it("says nothing when Equip worked, and why it did not", function()
		expect(ShopText.afterEquip("Equipped")).toBe("")
		expect(ShopText.afterEquip("NotOwned")).toBe("You do not own this yet")
		expect(ShopText.afterEquip("InMatch")).toBe("The Locker is closed during a match")
		expect(ShopText.afterEquip("Failed")).toBe("Something went wrong, please try again")
	end)

	it("names every category, for the shop's tabs and the Locker's slots", function()
		for _, category: Catalogue.Category in Catalogue.CATEGORIES do
			expect(ShopText.categoryName(category) ~= "").toBe(true)
			expect(ShopText.slotName(category) ~= "").toBe(true)
		end
		expect(ShopText.categoryName("HitEffect")).toBe("Hit effects")
		expect(ShopText.slotName("HitEffect")).toBe("Hit effect")
	end)

	it("asks before an expensive purchase", function()
		expect(ShopText.buyQuestion(item("glove_gold"), 4000)).toBe("Buy Golden Knuckle for 4,000 coins?")
	end)

	it("tells how to get an item, and how far the player is with a title", function()
		local numbers = { wins = 3, knockOffs = 700, questSets = 2 }
		local function howToGet(id: string, season: number?): string
			return ShopText.howToGet(item(id), numbers, season or 1)
		end
		expect(howToGet("glove_ocean")).toBe("Sold in the shop")
		expect(howToGet("glove_galaxy")).toBe("Robux exclusive")
		expect(howToGet("title_wins10")).toBe("Win 10 matches (3/10)")
		expect(howToGet("title_ko2000")).toBe("Knock off 2,000 players (700/2,000)")
		expect(howToGet("title_ko500")).toBe("Knock off 500 players (500/500)")
		expect(howToGet("title_quests1")).toBe("Finish every weekly quest in a week (1/1)")
		expect(howToGet("title_quests5")).toBe("Finish every weekly quest in 5 weeks (2/5)")
		expect(howToGet("glove_classic")).toBe("")
		-- A Battle Pass item says where it is in this season's pass.
		expect(howToGet("glove_lava")).toBe("Battle Pass tier 15 (Premium)")
		expect(howToGet("glove_coconut")).toBe("Battle Pass tier 5 (free)")
		expect(howToGet("title_beach")).toBe("Battle Pass tier 8 (free)")
		expect(howToGet("glove_lava", 2)).toBe("From an earlier Battle Pass season")
		expect(howToGet("glove_lava", 0)).toBe("From the Battle Pass")
	end)
end)
