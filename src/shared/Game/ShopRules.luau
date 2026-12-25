--!strict

-- What the shop shows for an item: what its button does for this player now, how many coins they are short of it or
-- would have left after it, and which of this week's picks stands on the banner. The shop's screen asks this, and the
-- server still decides every purchase (see Cosmetics.buy). Plain lookups, so every case can be tested.
local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)

-- What an item's button does:
--   Loading   nothing yet: the player's data is not there
--   Buy       buys it for coins
--   TooPoor   nothing: the player is short of coins (pressing it says how many)
--   Equip     puts it on: the player owns it
--   Equipped  nothing: the player is wearing it
--   Robux     buys it for Robux (one of the exclusives)
--   NotSold   nothing: the shop does not sell it (a Battle Pass item or a title)
export type Action = "Loading" | "Buy" | "TooPoor" | "Equip" | "Equipped" | "Robux" | "NotSold"

local ShopRules = {}

-- What the button of `item` does for a player with these coins and cosmetics (nil: not loaded yet).
function ShopRules.action(wallet: Cosmetics.Wallet?, item: Catalogue.Item): Action
	if wallet == nil then
		return "Loading"
	end
	if Cosmetics.owns(wallet.locker, item.id) then
		return if wallet.locker.equipped[item.category] == item.id then "Equipped" else "Equip"
	end
	if item.source == "Robux" then
		return "Robux"
	end
	local price = Catalogue.price(item)
	if price == nil then
		return "NotSold"
	end
	return if wallet.coins >= price then "Buy" else "TooPoor"
end

-- How many coins a player with `coins` is short of `price` (0: they have enough).
function ShopRules.short(coins: number, price: number): number
	return math.max(0, price - coins)
end

-- How many coins a player with `coins` has left after paying `price` (never below 0).
function ShopRules.left(coins: number, price: number): number
	return math.max(0, coins - price)
end

-- The pick on the banner of the "This week" tab: the rarest one, and the first of them if several are as rare.
function ShopRules.star(picks: { Catalogue.Item }): Catalogue.Item?
	local star: Catalogue.Item? = nil
	local highest = 0
	for _, item in picks do
		local rarity = table.find(Catalogue.RARITIES, item.rarity) or 0
		if rarity > highest then
			star = item
			highest = rarity
		end
	end
	return star
end

-- The item a list of cards shows in its panel: the chosen one, or the first card while none of them is chosen.
function ShopRules.shown(items: { Catalogue.Item }, chosen: string): Catalogue.Item?
	for _, item in items do
		if item.id == chosen then
			return item
		end
	end
	return items[1]
end

return ShopRules
