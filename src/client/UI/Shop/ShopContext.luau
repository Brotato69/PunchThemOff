--!strict

-- What every page and part of the shop works with, handed to each of them by the shop's window (see ShopWindow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopDesk = require(ReplicatedStorage.Shared.Game.ShopDesk)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ItemScenes = require(script.Parent.ItemScenes)

export type Shop = {
	-- What an item's button does, and the question before an expensive one.
	desk: ShopDesk.Desk,
	-- How the shop is laid out on this screen.
	layout: () -> ShopLayout.Layout,
	-- The item the player is looking at ("" for none).
	chosen: Vide.Source<string>,
	-- What the player wears, for the previews.
	worn: ItemScenes.Worn,
	-- Whether a preview may move (nothing lies over it).
	previewing: () -> boolean,
	-- When the player's coin boost ends (0: none is running).
	boostEndsAt: () -> number,
	-- Shows a few words for a moment.
	say: (words: string) -> (),
}

local ShopContext = {}

-- Builds something for the item that `item` gives, and builds it again when that changes. The result goes in the list
-- part of an instance's props.
function ShopContext.each(item: () -> Catalogue.Item?, build: (item: Catalogue.Item) -> Instance): any
	return Vide.values(function(): { Catalogue.Item }
		local now = item()
		return if now ~= nil then { now } else {}
	end, function(now: Catalogue.Item): Instance
		return build(now)
	end)
end

-- The part of an item's card that a controller selects to look at the item. A mouse or a thumb can press the card
-- anywhere, but a card that can be selected with its button inside it keeps a controller's selection going round between
-- the two: so the card itself cannot be selected, and this unseen part of it, next to the button, can.
function ShopContext.look(shop: Shop, item: Catalogue.Item, props: { [any]: any }): Instance
	props.Name = "Look"
	props.AutoButtonColor = false
	props.BackgroundTransparency = 1
	props.Text = ""
	props.Activated = function()
		shop.chosen(item.id)
	end
	return Vide.create("TextButton")(props)
end

return ShopContext
