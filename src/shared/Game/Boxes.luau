--!strict

-- The box rules (stage 9). A box holds one item from the coin shop: first its rarity is drawn by the odds in
-- Config.boxes (the opening screen shows them), then one shop item of that rarity, each as likely as the others. Pass
-- exclusives and Robux-only items are never in a box. An item the player already owns turns into coins (a share of its
-- price, Config.shop.duplicateShare). Boxes are only earned by finishing the weekly quests: they are never sold and
-- never come from anything bought, so they are not paid random items. Plain rules, so every one can be tested.
local Catalogue = require(script.Parent.Catalogue)
local Config = require(script.Parent.Parent.Config)
local Cosmetics = require(script.Parent.Cosmetics)

-- What was in a box: the item, and the coins it turned into if the player already had it (0 if it is new to them).
export type Opened = {
	item: string,
	coins: number,
}

-- The chance of a rarity, in percent.
export type Chance = {
	rarity: Catalogue.Rarity,
	percent: number,
}

local Boxes = {}

-- The shop items of a rarity, the same order in every server.
function Boxes.pool(rarity: Catalogue.Rarity): { Catalogue.Item }
	local pool: { Catalogue.Item } = {}
	for _, item in Catalogue.all() do
		if item.rarity == rarity and Catalogue.price(item) ~= nil then
			table.insert(pool, item)
		end
	end
	table.sort(pool, function(a, b)
		return a.id < b.id
	end)
	return pool
end

-- The real chance of each rarity, in percent: the odds of Config.boxes, shared out again over the rarities the shop has
-- items of (all four, unless the catalogue changed). Rarities without items are left out.
function Boxes.chances(): { Chance }
	local total = 0
	local chances: { Chance } = {}
	for _, rarity: Catalogue.Rarity in Catalogue.RARITIES do
		local odds = math.max(0, Config.boxes.odds[rarity])
		if odds > 0 and #Boxes.pool(rarity) > 0 then
			total += odds
			table.insert(chances, { rarity = rarity, percent = odds })
		end
	end
	for _, chance in chances do
		chance.percent = chance.percent * 100 / total
	end
	return chances
end

-- Draws a rarity by the chances. Nil if the shop has nothing a box can hold.
function Boxes.rollRarity(random: Random): Catalogue.Rarity?
	local chances = Boxes.chances()
	local roll = random:NextNumber() * 100
	for _, chance in chances do
		if roll < chance.percent then
			return chance.rarity
		end
		roll -= chance.percent
	end
	local last = chances[#chances]
	return if last ~= nil then last.rarity else nil
end

-- Opens a box for the player: draws an item and gives it to them, or its coins if they already have it. Nil if the
-- shop has nothing a box can hold. (Taking the box away is up to the caller.)
function Boxes.open(wallet: Cosmetics.Wallet, random: Random): Opened?
	local rarity: Catalogue.Rarity? = Boxes.rollRarity(random)
	if rarity == nil then
		return nil
	end
	local pool = Boxes.pool(rarity :: Catalogue.Rarity)
	local item = pool[random:NextInteger(1, #pool)]
	if Cosmetics.grant(wallet.locker, item.id) then
		return { item = item.id, coins = 0 }
	end
	local coins = math.floor(Catalogue.worth(item) * Config.shop.duplicateShare)
	wallet.coins += coins
	return { item = item.id, coins = coins }
end

return Boxes
