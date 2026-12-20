--!strict

-- The rules for a player's cosmetics (stage 8): what they own, what they wear in each slot, buying in the coin shop,
-- items earned (from the Battle Pass and boxes), titles earned at milestones, and which items are new to them. It works on the "locker" part of their saved data, so
-- every rule can be tested. The server applies these rules; a player's screen only asks (see CosmeticsService).
local Catalogue = require(script.Parent.Catalogue)
local Config = require(script.Parent.Parent.Config)

-- The cosmetics part of a player's saved data.
export type Locker = {
	-- The items they own besides the free defaults, by id.
	owned: { [string]: boolean },
	-- What they wear in each slot (by category), "" for an empty comic text or title slot.
	equipped: { [string]: string },
	-- Items they got but have not looked at in the Locker yet (for the Locker button's dot).
	unseen: { [string]: boolean },
}

-- What buying needs: the player's coins and their locker (their saved data has both).
export type Wallet = {
	coins: number,
	locker: Locker,
}

-- The player's numbers that titles are earned by: matches won, players knocked off, and weekly quest sets finished.
export type Milestones = {
	wins: number,
	knockOffs: number,
	questSets: number,
}

export type BuyResult = "Bought" | "Owned" | "NotForSale" | "TooPoor"
export type EquipResult = "Equipped" | "NotOwned" | "WrongSlot"

-- The player attribute that tells every screen what a player wears in each slot.
local ATTRIBUTES: { [Catalogue.Category]: string } = {
	Glove = "CosmeticGlove",
	Spring = "CosmeticSpring",
	HitEffect = "CosmeticHitEffect",
	Splash = "CosmeticSplash",
	ComicText = "CosmeticComicText",
	Title = "CosmeticTitle",
}

local Cosmetics = {
	ATTRIBUTES = ATTRIBUTES,
}

function Cosmetics.newLocker(): Locker
	local equipped: { [string]: string } = {}
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		equipped[category] = Catalogue.default(category)
	end
	return { owned = {}, equipped = equipped, unseen = {} }
end

function Cosmetics.owns(locker: Locker, id: string): boolean
	local item = Catalogue.item(id)
	if item ~= nil and item.source == "Default" then
		return true
	end
	return locker.owned[id] == true
end

-- Makes a loaded locker safe to use: lists of the wrong kind are emptied, and every slot holds an item of its own
-- category that the player owns (or is empty where that is allowed); anything else goes back to the default. Owned
-- items that are no longer in the catalogue are kept, in case they come back.
function Cosmetics.repair(raw: unknown): Locker
	local fresh = Cosmetics.newLocker()
	if typeof(raw) ~= "table" then
		return fresh
	end
	local given = raw :: any
	local function flags(list: unknown): { [string]: boolean }
		local kept: { [string]: boolean } = {}
		if typeof(list) == "table" then
			for id, value in list :: any do
				if typeof(id) == "string" and value == true then
					kept[id] = true
				end
			end
		end
		return kept
	end
	local locker: Locker = { owned = flags(given.owned), equipped = fresh.equipped, unseen = flags(given.unseen) }
	local equipped = if typeof(given.equipped) == "table" then given.equipped else {}
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		local id = equipped[category]
		if typeof(id) ~= "string" then
			continue
		end
		local item = Catalogue.item(id)
		local empty = id == "" and Catalogue.canBeEmpty(category)
		if empty or (item ~= nil and item.category == category and Cosmetics.owns(locker, id)) then
			locker.equipped[category] = id
		end
	end
	return locker
end

-- Buys an item in the coin shop: it must be sold for coins, not owned yet, and affordable. The coins are taken and the
-- item is the player's, new in their Locker.
function Cosmetics.buy(wallet: Wallet, id: string): BuyResult
	local item = Catalogue.item(id)
	local price = if item ~= nil then Catalogue.price(item) else nil
	if item == nil or price == nil then
		return "NotForSale"
	end
	if Cosmetics.owns(wallet.locker, id) then
		return "Owned"
	end
	if wallet.coins < price then
		return "TooPoor"
	end
	wallet.coins -= price
	wallet.locker.owned[id] = true
	wallet.locker.unseen[id] = true
	return "Bought"
end

-- Gives the player an item they earned (a Battle Pass reward or what was in a box), new in their Locker. Returns false
-- if they already had it (or there is no such item).
function Cosmetics.grant(locker: Locker, id: string): boolean
	if Catalogue.item(id) == nil or Cosmetics.owns(locker, id) then
		return false
	end
	locker.owned[id] = true
	locker.unseen[id] = true
	return true
end

-- Puts an owned item in its slot, or empties the comic text or title slot with "".
function Cosmetics.equip(locker: Locker, category: Catalogue.Category, id: string): EquipResult
	if id == "" then
		if not Catalogue.canBeEmpty(category) then
			return "WrongSlot"
		end
		locker.equipped[category] = ""
		return "Equipped"
	end
	local item = Catalogue.item(id)
	if item == nil or item.category ~= category then
		return "WrongSlot"
	end
	if not Cosmetics.owns(locker, id) then
		return "NotOwned"
	end
	locker.equipped[category] = id
	return "Equipped"
end

-- The player looked at a category in the Locker: nothing in it is new any more. Returns whether anything changed.
function Cosmetics.markSeen(locker: Locker, category: Catalogue.Category): boolean
	local changed = false
	for id in locker.unseen do
		local item = Catalogue.item(id)
		if item == nil or item.category == category then
			locker.unseen[id] = nil
			changed = true
		end
	end
	return changed
end

-- How far the player is towards a milestone title: their number of wins, knock-offs or weekly quest sets. Nil for a
-- title that is not earned by a number (a Battle Pass title).
function Cosmetics.reached(title: Catalogue.TitleLook, numbers: Milestones): number?
	local stat = title.stat
	if stat == "wins" then
		return numbers.wins
	elseif stat == "knockOffs" then
		return numbers.knockOffs
	elseif stat == "questSets" then
		return numbers.questSets
	end
	return nil
end

-- Gives the player every milestone title whose number they have reached and did not have yet. Returns the new ones.
function Cosmetics.unlockTitles(locker: Locker, numbers: Milestones): { string }
	local new: { string } = {}
	for _, item in Catalogue.inCategory("Title") do
		local title = item.title
		if title == nil or item.source ~= "Milestone" or locker.owned[item.id] then
			continue
		end
		local reached = Cosmetics.reached(title, numbers)
		local count = title.count
		if reached ~= nil and count ~= nil and reached >= count then
			locker.owned[item.id] = true
			locker.unseen[item.id] = true
			table.insert(new, item.id)
		end
	end
	return new
end

-- Whether a category has something new for the player (the Locker's dots).
function Cosmetics.isNew(locker: Locker, category: Catalogue.Category): boolean
	for id in locker.unseen do
		local item = Catalogue.item(id)
		if item ~= nil and item.category == category then
			return true
		end
	end
	return false
end

-- Whether anything in the Locker is new to the player (the Locker button's dot).
function Cosmetics.anyNew(locker: Locker): boolean
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		if Cosmetics.isNew(locker, category) then
			return true
		end
	end
	return false
end

-- Whether the coin shop has something the player does not own yet and has the coins for (the Shop button's dot), or
-- has such a thing in one category when one is given (the dots on the shop's tabs).
function Cosmetics.canAffordSomething(wallet: Wallet, category: Catalogue.Category?): boolean
	for _, item in Catalogue.all() do
		local price = Catalogue.price(item)
		local inCategory = category == nil or item.category == category
		if price ~= nil and inCategory and wallet.coins >= price and not Cosmetics.owns(wallet.locker, item.id) then
			return true
		end
	end
	return false
end

-- The items of a category in the order the Locker lists them: what the player owns first, then the rest, each in the
-- catalogue's order, so nothing moves when they put something on.
function Cosmetics.lockerOrder(locker: Locker, category: Catalogue.Category): { Catalogue.Item }
	local owned: { Catalogue.Item } = {}
	local locked: { Catalogue.Item } = {}
	for _, item in Catalogue.inCategory(category) do
		table.insert(if Cosmetics.owns(locker, item.id) then owned else locked, item)
	end
	for _, item in locked do
		table.insert(owned, item)
	end
	return owned
end

-- The coin shop's featured items for a week (Calendar.weekOf), shown on its "This week" tab: `count` items sold for
-- coins, picked the same way in every server, so every player sees the same ones all week.
function Cosmetics.featured(week: number, count: number): { Catalogue.Item }
	local pool: { Catalogue.Item } = {}
	for _, item in Catalogue.all() do
		if Catalogue.price(item) ~= nil then
			table.insert(pool, item)
		end
	end
	table.sort(pool, function(a, b)
		return a.id < b.id
	end)
	local random = Random.new(week)
	local picked: { Catalogue.Item } = {}
	for _ = 1, math.min(count, #pool) do
		table.insert(picked, table.remove(pool, random:NextInteger(1, #pool)) :: Catalogue.Item)
	end
	return picked
end

-- The name of the player attribute that says what they wear in a slot.
function Cosmetics.attribute(category: Catalogue.Category): string
	return ATTRIBUTES[category]
end

-- What a player wears in a slot, as the attributes on them say (see CosmeticsService). A body that is not a player's
-- (a test fighter, the training dummy), or a player whose data has not loaded yet, wears the free default.
function Cosmetics.wornBy(player: Instance?, category: Catalogue.Category): string
	local value = if player ~= nil then player:GetAttribute(ATTRIBUTES[category]) else nil
	return if typeof(value) == "string" then value else Catalogue.default(category)
end

-- The word a comic text set shows for a hit, by the damage the victim has after it (Config.effects): with 33% a punch,
-- the light word for the 1st punch, the medium one for the 2nd and the heavy one from the 3rd.
function Cosmetics.comicWord(look: Catalogue.ComicLook, damageAfter: number): string
	local effects = Config.effects
	if damageAfter >= effects.comicHeavyFrom then
		return look.heavy
	elseif damageAfter >= effects.comicMediumFrom then
		return look.medium
	end
	return look.light
end

-- Whether buying this asks "Sure?" first.
function Cosmetics.needsConfirm(price: number): boolean
	return price >= Config.shop.confirmFromPrice
end

return Cosmetics
