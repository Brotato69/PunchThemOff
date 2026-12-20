--!strict

-- The words players read in the coin shop and the Locker (as Bombastic's ShopText): what happened after they asked to
-- buy or equip something, the names of the categories, and how to get an item they do not own yet. One place, so the
-- wording is easy to change.
local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)
local HudText = require(script.Parent.HudText)
local Seasons = require(script.Parent.Seasons)

local ShopText = {}

-- What the server answers when a screen asks faster than any real player would, or before the player's data loaded.
local TOO_FAST = "Slow down a little"
local NOT_READY = "Your data is still loading, try again in a moment"
-- Any other answer, including "Failed" (the server could not be reached).
local FALLBACK = "Something went wrong, please try again"

-- After pressing Buy. A bought item is put on straight away (see CosmeticsService).
local buyMessages: { [string]: string } = {
	Bought = "Bought! You're using it now",
	Owned = "You already own this",
	NotForSale = "This is not sold in the shop",
	TooPoor = "Not enough coins yet",
	InMatch = "The shop is closed during a match",
	TooFast = TOO_FAST,
	NotReady = NOT_READY,
}

-- After pressing Equip. Nothing is said when it worked: the card already shows it.
local equipMessages: { [string]: string } = {
	Equipped = "",
	NotOwned = "You do not own this yet",
	WrongSlot = "That does not go in this slot",
	InMatch = "The Locker is closed during a match",
	TooFast = TOO_FAST,
	NotReady = NOT_READY,
}

-- The name of each category: on the shop's tabs, and on the Locker's slots.
local CATEGORY_NAMES: { [Catalogue.Category]: string } = {
	Glove = "Gloves",
	Spring = "Springs",
	HitEffect = "Hit effects",
	Splash = "Splashes",
	ComicText = "Comic text",
	Title = "Titles",
}
local SLOT_NAMES: { [Catalogue.Category]: string } = {
	Glove = "Glove",
	Spring = "Spring",
	HitEffect = "Hit effect",
	Splash = "Splash",
	ComicText = "Comic text",
	Title = "Title",
}

function ShopText.afterBuy(result: string): string
	return buyMessages[result] or FALLBACK
end

function ShopText.afterEquip(result: string): string
	return equipMessages[result] or FALLBACK
end

function ShopText.categoryName(category: Catalogue.Category): string
	return CATEGORY_NAMES[category]
end

function ShopText.slotName(category: Catalogue.Category): string
	return SLOT_NAMES[category]
end

-- The question before an expensive purchase (Cosmetics.needsConfirm).
function ShopText.buyQuestion(item: Catalogue.Item, price: number): string
	return `Buy {item.name} for {HudText.number(price)} coins?`
end

-- Where a Battle Pass item is: on a tier of the current season's pass (`season`), or in an earlier season's.
local function passTier(id: string, season: number): string
	local track, tier = Seasons.find(season, id)
	if track ~= nil and tier ~= nil then
		return if track == "Premium" then `Battle Pass tier {tier} (Premium)` else `Battle Pass tier {tier} (free)`
	end
	for earlier = season - 1, 1, -1 do
		if Seasons.find(earlier, id) ~= nil then
			return "From an earlier Battle Pass season"
		end
	end
	return "From the Battle Pass"
end

-- How a player gets an item they do not own yet, for its card in the Locker: a Battle Pass item says its tier in the
-- current season (`season`), and a milestone title shows how far they are.
function ShopText.howToGet(item: Catalogue.Item, numbers: Cosmetics.Milestones, season: number): string
	local title = item.title
	if item.source == "Shop" then
		return "Sold in the shop"
	elseif item.source == "Pass" then
		return passTier(item.id, season)
	elseif item.source == "Robux" then
		return "Robux exclusive"
	elseif item.source == "Milestone" and title ~= nil then
		local goal = title.count
		local have = Cosmetics.reached(title, numbers)
		if goal == nil or have == nil then
			return ""
		end
		local count = HudText.number(goal)
		local progress = `({HudText.number(math.min(have, goal))}/{count})`
		if title.stat == "wins" then
			return `Win {count} matches {progress}`
		elseif title.stat == "knockOffs" then
			return `Knock off {count} players {progress}`
		elseif goal == 1 then
			return `Finish every weekly quest in a week {progress}`
		end
		return `Finish every weekly quest in {count} weeks {progress}`
	end
	return ""
end

return ShopText
