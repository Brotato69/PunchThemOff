--!strict

-- The Robux offers (stage 10): what each of the game's developer products gives (a coin bundle, the coin boost or a
-- season's premium Battle Pass), and which exclusive cosmetic each game pass gives. Their prices and ids are in
-- Config.robux. An offer whose id is 0 is not made on Roblox yet, and the shop shows it as "coming soon". Plain
-- lookups, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

-- What one developer product gives.
export type Product = {
	-- Its name in the analytics and the Output: the coin bundle's id, "boost", or "premium_<season>".
	id: string,
	coins: number,
	-- Coin boost time, in seconds.
	boostSeconds: number,
	-- The season whose premium pass it is (0 if it is not one).
	premiumSeason: number,
}

-- A developer product (a coin bundle, the boost or a season's premium pass) or a game pass (an exclusive).
export type Kind = "Product" | "Pass"

-- What the shop knows about an offer's price: the Robux Roblox asks of this player (after any discount they get),
-- "Soon" while it cannot be bought (its id is 0, or it is off sale on Roblox), "Asking" while Roblox is being asked,
-- or "Unknown" when Roblox could not say.
export type Price = number | "Soon" | "Asking" | "Unknown"

local Offers = {}

-- Whether an offer can be bought: its developer product or game pass is made on Roblox (its id is not 0).
function Offers.forSale(id: number): boolean
	return id == id and id > 0 and id ~= math.huge
end

-- An offer's price from what Roblox says about it (the table MarketplaceService:GetProductInfoAsync returns): the
-- Robux the player pays, or "Soon" when it is not for sale (a game pass off sale has no price).
function Offers.priceFrom(info: any): Price
	if type(info) ~= "table" then
		return "Unknown"
	end
	local robux = info.PriceInRobux
	if info.IsForSale == false or type(robux) ~= "number" or robux ~= robux or robux <= 0 then
		return "Soon"
	end
	return robux
end

-- What the developer product `productId` gives, or nil if it is not one of the game's.
function Offers.product(productId: number, settings: Config.RobuxSettings?): Product?
	local robux = settings or Config.robux
	if not Offers.forSale(productId) then
		return nil
	end
	for _, bundle in robux.coinBundles do
		if bundle.productId == productId then
			return { id = bundle.id, coins = bundle.coins, boostSeconds = 0, premiumSeason = 0 }
		end
	end
	if robux.boost.productId == productId then
		return { id = "boost", coins = 0, boostSeconds = robux.boost.seconds, premiumSeason = 0 }
	end
	for season, id in robux.premium.products do
		if id == productId then
			return { id = `premium_{season}`, coins = 0, boostSeconds = 0, premiumSeason = season }
		end
	end
	return nil
end

-- The developer product an offer's name stands for (Product.id: a coin bundle's id, "boost" or "premium_<season>"),
-- whether or not it is made on Roblox yet; nil for a name that is none of these. (For testing in Studio.)
function Offers.named(name: string, settings: Config.RobuxSettings?): Product?
	local robux = settings or Config.robux
	for _, bundle in robux.coinBundles do
		if bundle.id == name then
			return { id = bundle.id, coins = bundle.coins, boostSeconds = 0, premiumSeason = 0 }
		end
	end
	if name == "boost" then
		return { id = "boost", coins = 0, boostSeconds = robux.boost.seconds, premiumSeason = 0 }
	end
	local season = tonumber(string.match(name, "^premium_(%d+)$"))
	if season ~= nil and season > 0 then
		return { id = name, coins = 0, boostSeconds = 0, premiumSeason = season }
	end
	return nil
end

-- The developer product of the premium pass of season `season` (0 if it is not made yet, or the season has none).
function Offers.premiumProduct(season: number, settings: Config.RobuxSettings?): number
	local robux = settings or Config.robux
	return robux.premium.products[season] or 0
end

-- The exclusive cosmetic (its item id) that the game pass `passId` gives, or nil if it is not one of the game's.
function Offers.exclusiveForPass(passId: number, settings: Config.RobuxSettings?): string?
	local robux = settings or Config.robux
	if not Offers.forSale(passId) then
		return nil
	end
	for _, exclusive in robux.exclusives do
		if exclusive.passId == passId then
			return exclusive.item
		end
	end
	return nil
end

-- The exclusive cosmetic `item` is sold as, or nil if it is not one.
function Offers.exclusive(item: string, settings: Config.RobuxSettings?): Config.Exclusive?
	local robux = settings or Config.robux
	for _, exclusive in robux.exclusives do
		if exclusive.item == item then
			return exclusive
		end
	end
	return nil
end

return Offers
