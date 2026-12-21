--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Catalogue)
local Config = require(script.Parent.Parent.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Offers = require(script.Parent.Offers)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The game's offers as if the owner had made every product on Roblox (the real ids are 0 until then).
local function made(): Config.RobuxSettings
	local settings = table.clone(Config.robux)
	settings.coinBundles = {}
	for index, bundle in Config.robux.coinBundles do
		local copy = table.clone(bundle)
		copy.productId = 1000 + index
		table.insert(settings.coinBundles, copy)
	end
	settings.boost = table.clone(Config.robux.boost)
	settings.boost.productId = 2000
	settings.exclusives = {}
	for index, exclusive in Config.robux.exclusives do
		local copy = table.clone(exclusive)
		copy.passId = 3000 + index
		table.insert(settings.exclusives, copy)
	end
	settings.premium = table.clone(Config.robux.premium)
	settings.premium.products = { 4001, 4002 }
	return settings
end

describe("Offers", function()
	it("sells the design's offers: four coin bundles, a 2x boost of an hour and three exclusives", function()
		local coins = {}
		local bestSellers = {}
		for _, bundle in Config.robux.coinBundles do
			table.insert(coins, bundle.coins)
			if bundle.bestSeller then
				table.insert(bestSellers, bundle.coins)
			end
		end
		expect(coins).toEqual({ 1000, 3000, 8000, 20000 })
		expect(bestSellers).toEqual({ 8000 })
		expect(Config.robux.boost.factor).toBe(2)
		expect(Config.robux.boost.seconds).toBe(3600)

		-- The exclusives are exactly the catalogue's Robux-only items.
		local robuxOnly = {}
		for _, item in Catalogue.all() do
			if item.source == "Robux" then
				table.insert(robuxOnly, item.id)
			end
		end
		local exclusives = {}
		for _, exclusive in Config.robux.exclusives do
			table.insert(exclusives, exclusive.item)
		end
		table.sort(robuxOnly)
		table.sort(exclusives)
		expect(exclusives).toEqual(robuxOnly)
	end)

	it("shows every offer as coming soon until the owner makes it on Roblox", function()
		for _, bundle in Config.robux.coinBundles do
			expect(Offers.forSale(bundle.productId)).toBe(false)
		end
		expect(Offers.forSale(Config.robux.boost.productId)).toBe(false)
		for _, exclusive in Config.robux.exclusives do
			expect(Offers.forSale(exclusive.passId)).toBe(false)
		end
		expect(Offers.forSale(Offers.premiumProduct(1))).toBe(false)
		expect(Offers.forSale(123)).toBe(true)
		expect(Offers.forSale(0 / 0)).toBe(false)
		expect(Offers.forSale(-5)).toBe(false)
		-- A product id of 0 is never taken for an offer.
		expect(Offers.product(0)).toBe(nil)
		expect(Offers.exclusiveForPass(0)).toBe(nil)
	end)

	it("knows what each developer product gives", function()
		local settings = made()
		expect(Offers.product(1001, settings)).toEqual({
			id = "coins_1000",
			coins = 1000,
			boostSeconds = 0,
			premiumSeason = 0,
		})
		expect(Offers.product(1003, settings)).toEqual({
			id = "coins_8000",
			coins = 8000,
			boostSeconds = 0,
			premiumSeason = 0,
		})
		expect(Offers.product(2000, settings)).toEqual({
			id = "boost",
			coins = 0,
			boostSeconds = 3600,
			premiumSeason = 0,
		})
		expect(Offers.product(4002, settings)).toEqual({
			id = "premium_2",
			coins = 0,
			boostSeconds = 0,
			premiumSeason = 2,
		})
		expect(Offers.product(999, settings)).toBe(nil)
	end)

	it("finds an offer by its name, made on Roblox or not", function()
		expect(Offers.named("coins_20000")).toEqual({
			id = "coins_20000",
			coins = 20000,
			boostSeconds = 0,
			premiumSeason = 0,
		})
		expect(Offers.named("boost")).toEqual({ id = "boost", coins = 0, boostSeconds = 3600, premiumSeason = 0 })
		expect(Offers.named("premium_3")).toEqual({ id = "premium_3", coins = 0, boostSeconds = 0, premiumSeason = 3 })
		expect(Offers.named("premium_x")).toBe(nil)
		expect(Offers.named("coins_5")).toBe(nil)
	end)

	it("knows each season's premium product, and which exclusive each game pass gives", function()
		local settings = made()
		expect(Offers.premiumProduct(1, settings)).toBe(4001)
		expect(Offers.premiumProduct(2, settings)).toBe(4002)
		expect(Offers.premiumProduct(3, settings)).toBe(0)
		expect(Offers.exclusiveForPass(3001, settings)).toBe("glove_galaxy")
		expect(Offers.exclusiveForPass(3003, settings)).toBe("text_mega")
		expect(Offers.exclusiveForPass(4001, settings)).toBe(nil)
		local exclusive = Offers.exclusive("hit_rainbow", settings)
		expect(exclusive and exclusive.passId).toBe(3002)
		expect(Offers.exclusive("glove_ocean", settings)).toBe(nil)
	end)

	it("reads an offer's price from what Roblox says about it", function()
		expect(Offers.priceFrom({ PriceInRobux = 99, IsForSale = true })).toBe(99)
		-- A developer product's answer has no IsForSale; the price the player pays is PriceInRobux, after a discount.
		expect(Offers.priceFrom({ PriceInRobux = 80, UserBasePriceInRobux = 99 })).toBe(80)
		expect(Offers.priceFrom({ PriceInRobux = 499, IsForSale = false })).toBe("Soon")
		-- A game pass that is off sale has no price.
		expect(Offers.priceFrom({ IsForSale = true })).toBe("Soon")
		expect(Offers.priceFrom({ PriceInRobux = 0 / 0 })).toBe("Soon")
		expect(Offers.priceFrom({ PriceInRobux = 0 })).toBe("Soon")
		expect(Offers.priceFrom(nil)).toBe("Unknown")
		expect(Offers.priceFrom("nonsense")).toBe("Unknown")
	end)
end)
