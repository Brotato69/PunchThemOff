--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Catalogue = require(script.Parent.Catalogue)
local UiNavigation = require(script.Parent.UiNavigation)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("UiNavigation", function()
	it("preserves permanent shop destinations and maps every category to Cosmetics", function()
		expect(UiNavigation.section("Picks")).toBe("Picks")
		expect(UiNavigation.section("Robux")).toBe("Robux")
		expect(UiNavigation.section("Cosmetics")).toBe("Cosmetics")
		for _, category: Catalogue.Category in Catalogue.CATEGORIES do
			expect(UiNavigation.section(category)).toBe("Cosmetics")
		end
	end)

	it("includes all and only coin shop categories, including future categories with sale items", function()
		local categories = UiNavigation.sections("Cosmetics")
		for _, category: Catalogue.Category in Catalogue.CATEGORIES do
			expect(table.find(categories, category) ~= nil).toBe(#Catalogue.forSale(category) > 0)
		end
		expect(UiNavigation.filter("Title")).toBeNil()
	end)

	it("filters a Locker deep link without losing its category", function()
		expect(UiNavigation.sections("Glove")).toEqual({ "Glove" })
		expect(UiNavigation.sections("Spring")).toEqual({ "Spring" })
		expect(UiNavigation.sections("unknown")).toEqual(UiNavigation.categories())
	end)

	it("keeps the first experience clear but never blocks a match", function()
		expect(UiNavigation.showPrimary(true, false, false, false)).toBe(false)
		expect(UiNavigation.showPrimary(true, true, false, false)).toBe(true)
		expect(UiNavigation.showPrimary(true, false, true, false)).toBe(true)
		expect(UiNavigation.showPrimary(false, true, true, false)).toBe(false)
		expect(UiNavigation.showPrimary(true, true, true, true)).toBe(false)
	end)

	it("combines the two rewards indicators", function()
		expect(UiNavigation.rewardNews(false, false)).toBe(false)
		expect(UiNavigation.rewardNews(true, false)).toBe(true)
		expect(UiNavigation.rewardNews(false, true)).toBe(true)
		expect(UiNavigation.rewardNews(true, true)).toBe(true)
	end)

	it("accepts only known telemetry events and catalogue items", function()
		expect(UiNavigation.validShopEvent("ShopOpened", "")).toBe(true)
		expect(UiNavigation.validShopEvent("ShopOpened", "abc")).toBe(false)
		expect(UiNavigation.validShopEvent("ShopSectionViewed", "Glove")).toBe(true)
		expect(UiNavigation.validShopEvent("ShopSectionViewed", "Title")).toBe(false)
		expect(UiNavigation.validShopEvent("ShopItemPreviewed", "glove_gold")).toBe(true)
		expect(UiNavigation.validShopEvent("ShopItemPreviewed", "glove_galaxy")).toBe(true)
		expect(UiNavigation.validShopEvent("ShopItemPreviewed", "title_wins10")).toBe(false)
		expect(UiNavigation.validShopEvent("ShopItemPreviewed", "invalid")).toBe(false)
		expect(UiNavigation.validShopEvent("PurchaseConfirmed", "glove_gold")).toBe(false)
	end)
end)
