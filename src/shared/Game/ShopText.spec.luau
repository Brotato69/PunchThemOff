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
		local numbers = { wins = 3, knockOffs = 700 }
		expect(ShopText.howToGet(item("glove_ocean"), numbers)).toBe("Sold in the shop")
		expect(ShopText.howToGet(item("glove_lava"), numbers)).toBe("From the Battle Pass")
		expect(ShopText.howToGet(item("glove_galaxy"), numbers)).toBe("Robux exclusive")
		expect(ShopText.howToGet(item("title_wins10"), numbers)).toBe("Win 10 matches (3/10)")
		expect(ShopText.howToGet(item("title_ko2000"), numbers)).toBe("Knock off 2,000 players (700/2,000)")
		expect(ShopText.howToGet(item("title_ko500"), numbers)).toBe("Knock off 500 players (500/500)")
		expect(ShopText.howToGet(item("glove_classic"), numbers)).toBe("")
	end)
end)
