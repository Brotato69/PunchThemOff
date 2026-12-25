--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ShopRules = require(script.Parent.ShopRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function item(id: string): Catalogue.Item
	local found = Catalogue.item(id)
	assert(found ~= nil, `{id} is in the catalogue`)
	return found
end

local function wallet(coins: number, owned: { string }?): Cosmetics.Wallet
	local locker = Cosmetics.newLocker()
	local mine: { string } = owned or {}
	for _, id in mine do
		locker.owned[id] = true
	end
	return { coins = coins, locker = locker }
end

describe("ShopRules", function()
	it("offers an item to buy once the player has its price, to the coin", function()
		-- Lime Pop is Rare: 600 coins.
		expect(ShopRules.action(wallet(600), item("glove_lime"))).toBe("Buy")
		expect(ShopRules.action(wallet(599), item("glove_lime"))).toBe("TooPoor")
		expect(ShopRules.action(wallet(0), item("glove_lime"))).toBe("TooPoor")
	end)

	it("offers what the player owns to wear, whatever their coins", function()
		local mine = wallet(0, { "glove_lime", "glove_ocean" })
		expect(ShopRules.action(mine, item("glove_lime"))).toBe("Equip")
		mine.locker.equipped.Glove = "glove_lime"
		expect(ShopRules.action(mine, item("glove_lime"))).toBe("Equipped")
		expect(ShopRules.action(mine, item("glove_ocean"))).toBe("Equip")
	end)

	it("sells the exclusives for Robux until the player owns them", function()
		expect(ShopRules.action(wallet(100000), item("glove_galaxy"))).toBe("Robux")
		expect(ShopRules.action(wallet(0, { "glove_galaxy" }), item("glove_galaxy"))).toBe("Equip")
	end)

	it("sells no Battle Pass items or titles", function()
		expect(ShopRules.action(wallet(100000), item("glove_lava"))).toBe("NotSold")
		expect(ShopRules.action(wallet(100000), item("title_wins10"))).toBe("NotSold")
	end)

	it("offers nothing until the player's data is there", function()
		expect(ShopRules.action(nil, item("glove_lime"))).toBe("Loading")
	end)

	it("agrees with what the server does about every item in the coin shop", function()
		for _, coins in { 0, 200, 600, 1500, 4000 } do
			for _, entry in Catalogue.all() do
				local mine = wallet(coins)
				local action = ShopRules.action(mine, entry)
				if entry.source == "Shop" then
					local answer = Cosmetics.buy(mine, entry.id)
					expect(answer).toBe(if action == "Buy" then "Bought" else "TooPoor")
				end
			end
		end
	end)

	it("says how many coins are missing, or left after buying, and never less than none", function()
		expect(ShopRules.short(2450, 4000)).toBe(1550)
		expect(ShopRules.short(4000, 4000)).toBe(0)
		expect(ShopRules.short(5000, 4000)).toBe(0)
		expect(ShopRules.left(4450, 4000)).toBe(450)
		expect(ShopRules.left(4000, 4000)).toBe(0)
		expect(ShopRules.left(100, 4000)).toBe(0)
	end)

	it("puts the rarest pick on the banner, and the first of equals", function()
		local copper, gold = item("spring_copper"), item("glove_gold")
		local gum, tropical = item("hit_bubblegum"), item("text_tropical")
		expect(ShopRules.star({ copper, gold, gum })).toBe(gold)
		expect(ShopRules.star({ copper, gum, tropical })).toBe(gum)
		expect(ShopRules.star({ copper })).toBe(copper)
		expect(ShopRules.star({})).toBeNil()
	end)

	it("shows the chosen card, or the first one while none of them is chosen", function()
		local gloves = Catalogue.forSale("Glove")
		expect(ShopRules.shown(gloves, "glove_gold")).toBe(item("glove_gold"))
		expect(ShopRules.shown(gloves, "")).toBe(gloves[1])
		-- An item of another tab is not one of these cards.
		expect(ShopRules.shown(gloves, "spring_copper")).toBe(gloves[1])
		expect(ShopRules.shown({}, "glove_gold")).toBeNil()
	end)
end)
