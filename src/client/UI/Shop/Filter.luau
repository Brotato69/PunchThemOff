--!strict

-- The filter of the shop's Cosmetics tab: a button that says which category shows ("Filter: All"), and a small window
-- over the shop with every category to choose from, each with its picture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local UiNavigation = require(ReplicatedStorage.Shared.Game.UiNavigation)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Overlay = require(script.Parent.Overlay)
local ShopIcons = require(script.Parent.ShopIcons)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

local Filter = {}

-- The small window: its width with the categories in one column and in two, the height of its title, of each category and
-- between them, and a category's picture.
local WIDTH, WIDE = 330, 480
local TITLE = 58
local ROW, ROW_GAP = 48, 8
local PICTURE = 32
local EDGE = 14

export type Props = {
	-- The shop's open tab, which can be a category (see UiNavigation).
	tab: () -> string,
	-- The largest the small window may be.
	room: () -> Vector2,
	choose: (tab: string) -> (),
	close: () -> (),
}

-- An arrow down of two bars, in the middle of its parent.
local function arrow(): { Instance }
	local bars: { Instance } = {}
	for _, side in { -1, 1 } do
		table.insert(
			bars,
			create("Frame")({
				Name = "Bar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, side * 4, 0.5, 0),
				Size = UDim2.fromOffset(13, 4),
				Rotation = -side * 45,
				BackgroundColor3 = ShopStyle.NAVY,
				BorderSizePixel = 0,
				ShopStyle.corner(2),
			})
		)
	end
	return bars
end

-- The button that opens the small window. Set where it goes with the props.
function Filter.button(tab: () -> string, open: () -> (), props: { [any]: any }): Instance
	props.Name = "Filter"
	props.Color = ShopStyle.MINT
	props.Activated = open
	table.insert(
		props,
		ShopStyle.text({
			Name = "Label",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Size = UDim2.new(1, -52, 0, 23),
			Text = function(): string
				local category: Catalogue.Category? = UiNavigation.filter(tab())
				return `Filter: {if category ~= nil then ShopText.categoryName(category) else "All"}`
			end,
		})
	)
	table.insert(
		props,
		create("Frame")({
			Name = "Arrow",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(24, 24),
			BackgroundTransparency = 1,
			arrow(),
		})
	)
	return ShopStyle.button(props)
end

-- The small window. For use inside a Vide component that only exists while it is open.
function Filter.window(props: Props): Instance
	local chosen = Vide.untrack(function(): string
		return UiNavigation.filter(props.tab()) or UiNavigation.COSMETICS
	end)
	local options: { Instance } = {}
	local function option(tab: string, name: string)
		local open = tab == chosen
		table.insert(
			options,
			ShopStyle.button({
				Name = `Filter_{tab}`,
				LayoutOrder = #options + 1,
				Color = if open then ShopStyle.CORAL else ShopStyle.MINT,
				Activated = function()
					props.choose(tab)
				end,
				create("Frame")({
					Name = "Picture",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
					Size = UDim2.fromOffset(PICTURE, PICTURE),
					BackgroundTransparency = 1,
					-- (All of them together have the picture of the tab itself.)
					ShopIcons.tab(tab, PICTURE),
				}),
				ShopStyle.text({
					Name = "Label",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, PICTURE + 22, 0.5, 0),
					Size = UDim2.new(1, -(PICTURE + 32), 0, 23),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = if open then ShopStyle.WHITE else ShopStyle.NAVY,
					Text = name,
				}),
			})
		)
	end
	option(UiNavigation.COSMETICS, "All cosmetics")
	for _, category: Catalogue.Category in UiNavigation.categories() do
		option(category, ShopText.categoryName(category))
	end
	-- The categories stand in one column, or in two on a screen too low for that (a small phone): every one shows at once.
	local function height(columns: number): number
		local rows = math.ceil(#options / columns)
		return TITLE + rows * ROW + (rows - 1) * ROW_GAP + 2 * ShopStyle.SCROLL_MARGIN + EDGE
	end
	local function columns(): number
		return if height(1) > props.room().Y then 2 else 1
	end

	return Overlay({
		name = "FilterWindow",
		size = function(): Vector2
			return Vector2.new(if columns() > 1 then WIDE else WIDTH, height(columns())):Min(props.room())
		end,
		layer = 19,
		onCancel = props.close,
		first = `Filter_{chosen}`,
		content = {
			ShopStyle.text({
				Name = "Title",
				Position = UDim2.fromOffset(EDGE + 4, 14),
				Size = UDim2.new(1, -(EDGE + 74), 0, 32),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "Show",
				Headline = true,
			}),
			ShopStyle.button({
				Name = "CloseFilter",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -10, 0, 9),
				Size = UDim2.fromOffset(46, 42),
				Color = ShopStyle.RED,
				Radius = 12,
				Activated = props.close,
				ShopStyle.sign("Cross", 22, 7),
			}),
			ShopStyle.scroller({
				Name = "Options",
				Position = UDim2.fromOffset(EDGE - ShopStyle.SCROLL_MARGIN, TITLE),
				Size = UDim2.new(1, -2 * EDGE + 2 * ShopStyle.SCROLL_MARGIN + ShopStyle.SCROLL_BAR, 1, -(TITLE + EDGE)),
				create("UIGridLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					CellSize = function(): UDim2
						return UDim2.new(1 / columns(), -ROW_GAP * (columns() - 1) / columns(), 0, ROW)
					end,
					CellPadding = UDim2.fromOffset(ROW_GAP, ROW_GAP),
				}),
				options,
			}),
		},
	})
end

return Filter
