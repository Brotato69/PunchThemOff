--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Catalogue)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local LOOK_FIELD: { [Catalogue.Category]: string } = {
	Glove = "glove",
	Spring = "spring",
	HitEffect = "hit",
	Splash = "splash",
	ComicText = "comic",
	Title = "title",
}

-- How many items of a category come from a source.
local function count(category: Catalogue.Category, source: Catalogue.Source?): number
	local found = 0
	for _, item in Catalogue.inCategory(category) do
		if source == nil or item.source == source then
			found += 1
		end
	end
	return found
end

describe("Catalogue", function()
	it("has the design's launch content (8 gloves, 4 springs, 5 hit effects, 5 splashes, 6 comic text sets)", function()
		-- Plus the 12 new items of season 1's Battle Pass, which gives 21 cosmetics (see Seasons).
		expect(count("Glove") - 4).toBe(8)
		expect(count("Spring") - 2).toBe(4)
		expect(count("HitEffect") - 2).toBe(5)
		expect(count("Splash") - 2).toBe(5)
		expect(count("ComicText") - 2).toBe(6)
		local cosmetics: { Catalogue.Category } = { "Glove", "Spring", "HitEffect", "Splash", "ComicText" }
		local pass = 0
		for _, category: Catalogue.Category in cosmetics do
			pass += count(category, "Pass")
		end
		expect(pass).toBe(21)
	end)

	it("gives one free default in every category except comic text and titles", function()
		local filled: { Catalogue.Category } = { "Glove", "Spring", "HitEffect", "Splash" }
		for _, category: Catalogue.Category in filled do
			expect(count(category, "Default")).toBe(1)
			expect(Catalogue.item(Catalogue.default(category))).never.toBeNil()
			expect(Catalogue.canBeEmpty(category)).toBe(false)
		end
		local empty: { Catalogue.Category } = { "ComicText", "Title" }
		for _, category: Catalogue.Category in empty do
			expect(count(category, "Default")).toBe(0)
			expect(Catalogue.default(category)).toBe("")
			expect(Catalogue.canBeEmpty(category)).toBe(true)
		end
	end)

	it("gives every item the look of its own category, and no other", function()
		for _, item in Catalogue.all() do
			local raw = item :: any
			for category, field in LOOK_FIELD do
				if category == item.category then
					expect(raw[field]).never.toBeNil()
				else
					expect(raw[field]).toBeNil()
				end
			end
		end
	end)

	it("prices shop items by their rarity, and sells nothing else for coins", function()
		for _, item in Catalogue.all() do
			local price = Catalogue.price(item)
			if item.source == "Shop" then
				expect(price).toBe(({ Common = 200, Rare = 600, Epic = 1500, Legendary = 4000 } :: any)[item.rarity])
			else
				expect(price).toBeNil()
			end
		end
	end)

	it("has the three Robux exclusives: a glove, a hit effect and a comic text set, at Epic or Legendary", function()
		local categories: { string } = {}
		for _, item in Catalogue.all() do
			if item.source == "Robux" then
				table.insert(categories, item.category)
				expect(item.rarity == "Epic" or item.rarity == "Legendary").toBe(true)
			end
		end
		table.sort(categories)
		expect(categories).toEqual({ "ComicText", "Glove", "HitEffect" })
	end)

	it("never sells a title: titles come from milestones and the Battle Pass's free track", function()
		for _, item in Catalogue.inCategory("Title") do
			expect(item.source == "Milestone" or item.source == "Pass").toBe(true)
			expect(Catalogue.price(item)).toBeNil()
		end
	end)

	it("gives every milestone title a number to reach, and a Battle Pass title none", function()
		for _, item in Catalogue.inCategory("Title") do
			local title = item.title :: Catalogue.TitleLook
			if item.source == "Milestone" then
				expect(title.stat).never.toBeNil()
				expect((title.count :: number) > 0).toBe(true)
			else
				expect(title.stat).toBeNil()
				expect(title.count).toBeNil()
			end
		end
	end)

	it("knows what any item is worth by its rarity, sold in the shop or not", function()
		expect(Catalogue.worth(Catalogue.item("glove_lava") :: Catalogue.Item)).toBe(4000)
		expect(Catalogue.worth(Catalogue.item("glove_coconut") :: Catalogue.Item)).toBe(200)
	end)

	it("lists each category in its order", function()
		local orders: { number } = {}
		for _, item in Catalogue.inCategory("Glove") do
			table.insert(orders, item.order)
		end
		expect(orders).toEqual({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 })
	end)

	it("lists what the coin shop sells in a category, in its order", function()
		local gloves: { string } = {}
		for _, item in Catalogue.forSale("Glove") do
			table.insert(gloves, item.id)
		end
		expect(gloves).toEqual({ "glove_ocean", "glove_lime", "glove_gold" })
		expect(#Catalogue.forSale("Title")).toBe(0)
		local sold = 0
		for _, category: Catalogue.Category in Catalogue.CATEGORIES do
			sold += #Catalogue.forSale(category)
		end
		expect(sold).toBe(12)
	end)

	it("falls back to the default look for an empty slot or an item that is gone", function()
		expect(Catalogue.gloveLook("no_such_glove")).toBe(Catalogue.gloveLook("glove_classic"))
		expect(Catalogue.springLook("")).toBe(Catalogue.springLook("spring_steel"))
		expect(Catalogue.hitLook("glove_ocean")).toBe(Catalogue.hitLook("hit_star"))
		expect(Catalogue.splashLook("")).toBe(Catalogue.splashLook("splash_classic"))
		expect(Catalogue.comicLook("")).toBeNil()
		expect(Catalogue.titleLook("")).toBeNil()
		expect((Catalogue.comicLook("text_classic") :: Catalogue.ComicLook).heavy).toBe("WHAM!")
	end)
end)
