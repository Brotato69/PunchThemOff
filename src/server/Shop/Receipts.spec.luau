--!strict

-- Tests the paying of Robux purchases: what each product pays, and that Roblox is told "granted" only once it really
-- was paid and saved.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local Receipts = require(script.Parent.Receipts)

local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

type Asked = { userId: number, purchaseId: string, product: Offers.Product }

-- The game's offers as if the owner had made them on Roblox: bundles 101 to 104, the boost 200, season 1's premium 301.
local function made(): Config.RobuxSettings
	local settings = table.clone(Config.robux)
	settings.coinBundles = {}
	for index, bundle in Config.robux.coinBundles do
		local copy = table.clone(bundle)
		copy.productId = 100 + index
		table.insert(settings.coinBundles, copy)
	end
	settings.boost = table.clone(Config.robux.boost)
	settings.boost.productId = 200
	settings.premium = table.clone(Config.robux.premium)
	settings.premium.products = { 301 }
	return settings
end

describe("Receipts", function()
	local asked: { Asked }
	local saved: boolean
	local deps: Receipts.Deps

	local function process(productId: number, purchaseId: string?): Enum.ProductPurchaseDecision
		return Receipts.process(deps, { ProductId = productId, PlayerId = 77, PurchaseId = purchaseId or "abc" })
	end

	beforeEach(function()
		asked = {}
		saved = true
		local stand = {} :: any
		stand.payReceipt = function(userId: number, purchaseId: string, product: Offers.Product): (boolean, any)
			table.insert(asked, { userId = userId, purchaseId = purchaseId, product = product })
			return saved, nil
		end
		deps = {
			data = stand :: PlayerDataApi.PlayerData,
			onPaid = function() end,
			settings = made(),
		}
	end)

	it("pays a coin bundle and says it was granted once it is saved", function()
		expect(process(103)).toBe(Enum.ProductPurchaseDecision.PurchaseGranted)
		expect(#asked).toBe(1)
		expect(asked[1].userId).toBe(77)
		expect(asked[1].purchaseId).toBe("abc")
		expect(asked[1].product.coins).toBe(8000)
		expect(asked[1].product.boostSeconds).toBe(0)
	end)

	it("pays an hour of boost for the boost, and the premium pass of its season", function()
		process(200, "boost")
		expect(asked[1].product).toEqual({ id = "boost", coins = 0, boostSeconds = 3600, premiumSeason = 0 })
		process(301, "premium")
		expect(asked[2].product).toEqual({ id = "premium_1", coins = 0, boostSeconds = 0, premiumSeason = 1 })
	end)

	it("says 'not yet' when the purchase could not be paid and saved, so Roblox reports it again", function()
		saved = false
		expect(process(101)).toBe(Enum.ProductPurchaseDecision.NotProcessedYet)
	end)

	it("pays nothing for a product that is not one of the game's, or one that is not made yet", function()
		expect(process(999)).toBe(Enum.ProductPurchaseDecision.NotProcessedYet)
		expect(process(0)).toBe(Enum.ProductPurchaseDecision.NotProcessedYet)
		expect(#asked).toBe(0)
	end)

	it("pays nothing for a purchase without its number, which could not be told apart from another", function()
		for _, purchaseId in { false, "", 12 } :: { any } do
			local receipt = { ProductId = 103, PlayerId = 77, PurchaseId = if purchaseId then purchaseId else nil }
			expect(Receipts.process(deps, receipt)).toBe(Enum.ProductPurchaseDecision.NotProcessedYet)
		end
		expect(#asked).toBe(0)
	end)

	it("says 'not yet' instead of failing when paying goes wrong", function()
		local stand = {} :: any
		stand.payReceipt = function(): (boolean, any)
			error("the data store is down")
		end
		deps.data = stand :: PlayerDataApi.PlayerData
		expect(process(101)).toBe(Enum.ProductPurchaseDecision.NotProcessedYet)
	end)
end)
