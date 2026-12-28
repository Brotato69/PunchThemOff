--!strict

-- The Cosmetics tab: every item sold for coins on one page that scrolls, category by category, or only the category the
-- filter is set to. On a computer or a tablet the filter's button stands above the cards; on a phone it stands beside the
-- tabs (see ShopWindow), so the low page is all for the cards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local UiNavigation = require(ReplicatedStorage.Shared.Game.UiNavigation)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Filter = require(script.Parent.Filter)
local ShopCard = require(script.Parent.ShopCard)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create
local derive = Vide.derive

type Shape = {
	-- The narrowest a card gets, and its height.
	narrowest: number,
	height: number,
}

-- The room above the cards for the filter's button, and that button's size, in pixels.
local HEADER = 54
local FILTER = Vector2.new(230, 44)
-- A category's name, and the room between two categories.
local NAME = 32
local CATEGORY_GAP = 16
-- The cards: tall ones, or wide ones on a page lower than this, so that more than one row shows there.
local TALL: Shape = { narrowest = 146, height = 214 }
local WIDE: Shape = { narrowest = 210, height = 108 }
local LOW_PAGE = 340
local GAP = 10
local MARGIN = ShopStyle.SCROLL_MARGIN

-- The most cards side by side: four, or fewer while no category has that many items, so the cards fill the page instead
-- of leaving a column empty in every category. (The same with a filter on, so the cards keep their size.)
local function mostColumns(): number
	local most = 1
	for _, category: Catalogue.Category in UiNavigation.categories() do
		most = math.max(most, #Catalogue.forSale(category))
	end
	return math.min(most, 4)
end

local function CosmeticsPage(shop: ShopContext.Shop, tab: () -> string, openFilter: () -> ()): Instance
	local layout = shop.layout
	local most = mostColumns()
	local function isWide(): boolean
		return layout().page.Y < LOW_PAGE
	end
	local grid = derive(function(): { columns: number, width: number, height: number }
		local shape = if isWide() then WIDE else TALL
		local columns, width = ShopLayout.cards(layout().page.X - 2 * MARGIN, shape.narrowest, GAP, most)
		return { columns = columns, width = width, height = shape.height }
	end)
	local function header(): number
		return if layout().column then HEADER else 0
	end

	local function section(category: Catalogue.Category, order: number): Instance
		local items = Catalogue.forSale(category)
		local cards: { Instance } = {}
		for place, item in items do
			table.insert(
				cards,
				ShopCard(shop, {
					item = item,
					order = place,
					big = false,
					wide = isWide,
					chosen = function(): boolean
						return shop.chosen() == item.id
					end,
				})
			)
		end
		local function height(): number
			local rows = math.ceil(#items / grid().columns)
			return rows * grid().height + (rows - 1) * GAP
		end
		return create("Frame")({
			Name = category,
			LayoutOrder = order,
			Size = function(): UDim2
				return UDim2.new(1, 0, 0, NAME + height())
			end,
			BackgroundTransparency = 1,
			ShopStyle.text({
				Name = "CategoryName",
				Size = UDim2.new(1, -8, 0, NAME - 5),
				Text = ShopText.categoryName(category),
				TextXAlignment = Enum.TextXAlignment.Left,
				Headline = true,
			}),
			create("Frame")({
				Name = "Cards",
				Position = UDim2.fromOffset(0, NAME),
				Size = function(): UDim2
					return UDim2.new(1, 0, 0, height())
				end,
				BackgroundTransparency = 1,
				create("UIGridLayout")({
					CellSize = function(): UDim2
						return UDim2.fromOffset(grid().width, grid().height)
					end,
					CellPadding = UDim2.fromOffset(GAP, GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				cards,
			}),
		})
	end

	-- (Built again when the filter changes, so the page starts at its top.)
	local list = Vide.values(function(): { string }
		return { tab() }
	end, function(now: string): Instance
		local sections: { Instance } = {}
		for order, category: Catalogue.Category in UiNavigation.sections(now) do
			table.insert(sections, section(category, order))
		end
		return ShopStyle.scroller({
			Name = "Items",
			Position = function(): UDim2
				return UDim2.fromOffset(0, header())
			end,
			Size = function(): UDim2
				return UDim2.new(1, ShopStyle.SCROLL_BAR, 1, -header())
			end,
			create("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, CATEGORY_GAP),
			}),
			sections,
		})
	end)

	return create("Frame")({
		Name = "Cosmetics",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Filter.button(tab, openFilter, {
			Position = UDim2.fromOffset(MARGIN, 0),
			Size = UDim2.fromOffset(FILTER.X, FILTER.Y),
			Visible = function(): boolean
				return layout().column
			end,
		}),
		list :: any,
	})
end

return CosmeticsPage
