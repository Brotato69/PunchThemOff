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
	it(
		"has the design's launch content: 8 gloves, 4 springs, 5 hit effects, 5 splashes and 6 comic text sets",
		function()
			expect(count("Glove")).toBe(8)
			expect(count("Spring")).toBe(4)
			expect(count("HitEffect")).toBe(5)
			expect(count("Splash")).toBe(5)
			expect(count("ComicText")).toBe(6)
		end
	)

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

	it("never sells a title", function()
		for _, item in Catalogue.inCategory("Title") do
			expect(item.source).toBe("Milestone")
			expect(Catalogue.price(item)).toBeNil()
		end
	end)

	it("lists each category in its order", function()
		local orders: { number } = {}
		for _, item in Catalogue.inCategory("Glove") do
			table.insert(orders, item.order)
		end
		expect(orders).toEqual({ 0, 1, 2, 3, 4, 5, 6, 7 })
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
