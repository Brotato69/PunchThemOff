--!strict

-- Which menus the lobby shows and how the shop is divided (the owner's UI and shop update of 28 Dec 2026): three buttons
-- (Shop, Locker, Rewards) that wait until a new player has had their first fight or finished the tutorial, and three
-- parts in the shop (Featured, Cosmetics, Robux), of which Cosmetics shows every category or only the chosen one. Only
-- navigation: the server decides purchases, rewards and who joins a match. Plain lookups, so every case can be tested.
local Catalogue = require(script.Parent.Catalogue)

local UiNavigation = {}

-- The parts of the shop. (Players read "Featured" for the first one: this week's picks.)
UiNavigation.PICKS = "Picks"
UiNavigation.COSMETICS = "Cosmetics"
UiNavigation.ROBUX = "Robux"

-- The part of the shop that `tab` is in: one of the three, or a category, which is a filter inside Cosmetics. (The Locker
-- opens the shop on a category.)
function UiNavigation.section(tab: string): string
	if tab == UiNavigation.PICKS or tab == UiNavigation.ROBUX then
		return tab
	end
	return UiNavigation.COSMETICS
end

-- Every category with something for sale for coins, in the catalogue's order.
function UiNavigation.categories(): { Catalogue.Category }
	local categories: { Catalogue.Category } = {}
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		if #Catalogue.forSale(category) > 0 then
			table.insert(categories, category)
		end
	end
	return categories
end

-- The category that `tab` narrows Cosmetics to (nil: none, every category shows).
function UiNavigation.filter(tab: string): Catalogue.Category?
	for _, category: Catalogue.Category in UiNavigation.categories() do
		if tab == category then
			return category
		end
	end
	return nil
end

-- The categories that Cosmetics shows on `tab`: all of them, or only the one it is narrowed to.
function UiNavigation.sections(tab: string): { Catalogue.Category }
	local only: Catalogue.Category? = UiNavigation.filter(tab)
	return if only ~= nil then { only } else UiNavigation.categories()
end

-- Whether the Shop, Locker and Rewards buttons show: in the lobby with the player's data there, once they finished the
-- tutorial or were in a match on this visit, and not while they play Punch-a-Pop.
function UiNavigation.showPrimary(
	canShop: boolean,
	tutorialDone: boolean,
	enteredMatch: boolean,
	inPark: boolean
): boolean
	return canShop and (tutorialDone or enteredMatch) and not inPark
end

-- Whether the Rewards button has a dot: a Battle Pass tier they have not looked at, or a weekly box to open.
function UiNavigation.rewardNews(passNews: boolean, boxWaiting: boolean): boolean
	return passNews or boxWaiting
end

-- Whether a screen may report this to the analytics: only these events, with a part of the shop or an item it sells.
-- (Never used for purchases or progress.)
function UiNavigation.validShopEvent(event: string, value: string): boolean
	if event == "ShopOpened" or event == "ShopClosedWithoutPreview" then
		return value == ""
	elseif event == "ShopSectionViewed" then
		return value == UiNavigation.PICKS
			or value == UiNavigation.COSMETICS
			or value == UiNavigation.ROBUX
			or UiNavigation.filter(value) ~= nil
	elseif event == "ShopItemPreviewed" then
		local item = Catalogue.item(value)
		return item ~= nil and (item.source == "Shop" or item.source == "Robux")
	end
	return false
end

return UiNavigation
