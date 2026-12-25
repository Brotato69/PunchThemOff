--!strict

-- Pays players for what they buy with Robux as developer products (stage 10, adapted from Bombastic's Receipts): the
-- coin bundles, the coin boost and each season's premium Battle Pass. (The exclusive cosmetics are game passes, see
-- GamePasses.) Roblox reports every purchase here, also one the player made in another server or that a server could
-- not finish, and keeps reporting it until it is told the purchase was paid. That is only said once the purchase is
-- in the player's saved data, which remembers it, so a purchase is never lost and never paid twice.
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local RewardNotes = require(ReplicatedStorage.Shared.Game.RewardNotes)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)
local DevHooks = require(script.Parent.Parent.DevHooks)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)

export type Deps = {
	data: PlayerDataApi.PlayerData,
	-- Told about every purchase paid, with the player's coins after it (for the analytics).
	onPaid: (player: Player, paid: PlayerProfile.Paid) -> (),
	-- The offers and their ids (Config.robux unless a test gives its own).
	settings: Config.RobuxSettings?,
}

local Receipts = {}

-- Pays one purchase of `product` (Roblox's id for it: `purchaseId`) to the player with the user id `userId`, and tells
-- their screen and the analytics what it gave. Returns whether it is paid and saved.
local function pay(deps: Deps, userId: number, purchaseId: string, product: Offers.Product): boolean
	local granted, paid = deps.data.payReceipt(userId, purchaseId, product)
	local player = Players:GetPlayerByUserId(userId)
	if granted and paid ~= nil and player ~= nil then
		-- The purchase is paid and saved. Failing to tell somebody about it must not make it look unpaid.
		Safely.run("Shop", function()
			local notes = RewardNotes.fromPaid(paid)
			if #notes > 0 then
				Net.rewards:fire(player, notes)
			end
		end)
		Safely.run("Shop", function()
			deps.onPaid(player, paid)
		end)
	end
	return granted
end

-- What to tell Roblox about one purchase: that it is granted only once it is paid and saved, and "not yet" for
-- anything else (the player is not in this server, or it is not one of the game's products), so it is reported again
-- later (for a player who is not here: when they next join).
function Receipts.process(deps: Deps, receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local productId = tonumber(receipt.ProductId) or 0
	local userId = tonumber(receipt.PlayerId) or 0
	-- The number that makes this purchase pay only once. (Roblox always gives one. Without it, two purchases could not
	-- be told apart, so nothing is paid.)
	local purchaseId = receipt.PurchaseId
	if type(purchaseId) ~= "string" or purchaseId == "" then
		Log.error("Shop", `A purchase of product {productId} came without its number: not paid`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local product = Offers.product(productId, deps.settings)
	if product == nil then
		Log.warn("Shop", `A purchase of product {productId}, which is not one of the game's: not paid`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, granted = pcall(pay, deps, userId, purchaseId, product)
	if not ok then
		Log.error("Shop", `Paying purchase {purchaseId} ({product.id}) failed: {granted}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return if granted
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Starts paying purchases.
function Receipts.start(deps: Deps)
	-- Roblox allows only one of these in the whole game.
	MarketplaceService.ProcessReceipt = function(receipt: { [string]: any }): Enum.ProductPurchaseDecision
		return Receipts.process(deps, receipt)
	end

	-- Studio only: as if the player bought an offer with Robux, by its name: a coin bundle's id ("coins_1000"),
	-- "boost", "premium" (this season's pass) or "premium_<season>". It is paid exactly as a real purchase, whether or
	-- not the product is made on Roblox yet. Returns whether it was paid.
	DevHooks.add("Buy", function(player: Player, name: string): boolean
		local season = Seasons.numberAt(os.time())
		local product = Offers.named(if name == "premium" then `premium_{season}` else name, deps.settings)
		if product == nil then
			return false
		end
		return pay(deps, player.UserId, `studio-{HttpService:GenerateGUID(false)}`, product)
	end)
end

return Receipts
