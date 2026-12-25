--!strict

-- One category's tab: a card for every item sold for coins, and beside them the panel with the chosen item (the first
-- one until the player chooses). Where there is no room for the panel, a chosen item opens over the cards (see
-- ShopWindow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local ShopRules = require(ReplicatedStorage.Shared.Game.ShopRules)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ItemPanel = require(script.Parent.ItemPanel)
local ShopCard = require(script.Parent.ShopCard)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create
local derive = Vide.derive

-- The category's name above the cards, with the wave under it (only where the tabs stand in a column: on a phone the tab
-- itself says it), in pixels.
local HEADING = 72
-- The narrowest a card gets, the most side by side, the tallest one gets, and the room between cards.
local NARROWEST, MOST = 146, 4
local TALLEST = 328
local CARD_GAP = 10
local MARGIN = ShopStyle.SCROLL_MARGIN

local function CategoryPage(shop: ShopContext.Shop, category: Catalogue.Category): Instance
	local layout = shop.layout
	local items = Catalogue.forSale(category)
	local shown = derive(function(): Catalogue.Item?
		return if layout().panel > 0 then ShopRules.shown(items, shop.chosen()) else nil
	end)
	-- How wide the cards' part of the page is: all of it, or what the panel leaves with a line between them.
	local function cardsWidth(): number
		local now = layout()
		return now.page.X - (if now.panel > 0 then now.panel + 2 * now.gap else 0)
	end
	local function heading(): number
		return if layout().column then HEADING else 0
	end
	-- (A few items get wider cards, so they fill the row.)
	local most = math.clamp(#items, 2, MOST)
	local cell = derive(function(): UDim2
		local now = layout()
		local _, wide = ShopLayout.cards(cardsWidth() - 2 * MARGIN, NARROWEST, CARD_GAP, most)
		return UDim2.fromOffset(wide, math.min(TALLEST, now.page.Y - heading() - 2 * MARGIN))
	end)

	local cards: { Instance } = {}
	for order, item in items do
		table.insert(
			cards,
			ShopCard(shop, {
				item = item,
				order = order,
				big = false,
				chosen = function(): boolean
					local now = shown()
					return now ~= nil and now.id == item.id
				end,
			})
		)
	end

	return create("Frame")({
		Name = category,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ShopStyle.text({
			Name = "Heading",
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.fromOffset(380, 48),
			TextXAlignment = Enum.TextXAlignment.Left,
			Headline = true,
			Text = ShopText.categoryName(category),
			Visible = function(): boolean
				return layout().column
			end,
		}),
		ShopStyle.wave(6, 12, 4, ShopStyle.TURQUOISE, {
			Position = UDim2.fromOffset(6, 50),
			Size = UDim2.fromOffset(200, 12),
			Visible = function(): boolean
				return layout().column
			end,
		}),
		ShopStyle.scroller({
			Name = "Items",
			Position = function(): UDim2
				return UDim2.fromOffset(0, heading())
			end,
			Size = function(): UDim2
				return UDim2.new(0, cardsWidth() + ShopStyle.SCROLL_BAR, 1, -heading())
			end,
			create("UIGridLayout")({
				CellSize = cell,
				CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP + 2),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			cards,
		}),
		create("Frame")({
			Name = "Line",
			Position = function(): UDim2
				return UDim2.fromOffset(cardsWidth() + layout().gap - 1, 0)
			end,
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = ShopStyle.EDGE,
			BorderSizePixel = 0,
			Visible = function(): boolean
				return layout().panel > 0
			end,
		}),
		create("Frame")({
			Name = "Panel",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = function(): UDim2
				return UDim2.new(0, layout().panel, 1, 0)
			end,
			BackgroundTransparency = 1,
			ShopContext.each(shown, function(item: Catalogue.Item): Instance
				return ItemPanel.beside(shop, item)
			end),
		}),
	})
end

return CategoryPage
