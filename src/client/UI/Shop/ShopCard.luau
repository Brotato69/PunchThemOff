--!strict

-- A cosmetic's card in the shop: its picture, its name, its rarity, and what it costs or that the player has it. The
-- whole card is one button that opens the item's window; the button that buys it or puts it on is only there. The
-- picture stands above the words, or beside them on a card that is wider than tall (on a phone, whose pages are low).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ActionButton = require(script.Parent.ActionButton)
local ItemPicture = require(script.Parent.ItemPicture)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

-- The room along a card's edges and between its picture and its words, and the room between the lines, in pixels.
local EDGE = 8
local LINE_GAP = 4
-- How much of a wide card's width its picture gets, on a big and on a small card.
local BIG_PICTURE, SMALL_PICTURE = 0.46, 0.4
-- The largest letters of a name, on a big and on a small card, so the short names do not stand out.
local BIG_NAME, SMALL_NAME = 30, 22

export type Props = {
	item: Catalogue.Item,
	order: number,
	-- A big card has bigger letters, and also says what kind of thing the item is (on a tab that mixes them).
	big: boolean,
	-- Whether the picture stands beside the words.
	wide: () -> boolean,
	-- Whether the card shows as the chosen one.
	chosen: () -> boolean,
}

local function ShopCard(shop: ShopContext.Shop, props: Props): Instance
	local item = props.item
	local wide = props.wide
	local state = Vide.source(Enum.GuiState.Idle :: Enum.GuiState)
	-- The heights of the lines. On a phone the whole HUD is drawn smaller, so there they are bigger, and a long name may
	-- take two lines.
	local function pick(big: number, small: number, bigWide: number, smallWide: number): () -> number
		return function(): number
			if wide() then
				return if props.big then bigWide else smallWide
			end
			return if props.big then big else small
		end
	end
	local name = pick(29, 24, 48, 34)
	local pill = pick(24, 23, 27, 25)
	local price = pick(27, 24, 28, 24)
	local pictureWidth = if props.big then BIG_PICTURE else SMALL_PICTURE
	local kind = ShopText.slotName(item.category)
	-- On a wide card the kind of thing has a line of its own, under the rarity.
	local KIND = 21
	local function wordsHeight(): number
		return name() + pill() + price() + 2 * LINE_GAP + 2
	end

	return create("TextButton")({
		Name = item.id,
		LayoutOrder = props.order,
		AutoButtonColor = false,
		Selectable = true,
		BackgroundColor3 = ShopStyle.CARD,
		BorderSizePixel = 0,
		Text = "",
		Activated = function()
			shop.chosen(item.id)
		end,
		Vide.changed("GuiState", state) :: any,
		ShopStyle.corner(ShopStyle.ROUND),
		ShopStyle.edge(function(): Color3
			if props.chosen() then
				return ShopStyle.GREEN
			end
			return if state() == Enum.GuiState.Idle then ShopStyle.EDGE else ShopStyle.TURQUOISE
		end, function(): number
			return if props.chosen() then 4 elseif state() == Enum.GuiState.Idle then 2 else 3
		end),
		ShopStyle.shadow(8),
		create("Frame")({
			Name = "PictureRoom",
			Position = UDim2.fromOffset(EDGE, EDGE),
			Size = function(): UDim2
				if wide() then
					return UDim2.new(pictureWidth, -EDGE, 1, -2 * EDGE)
				end
				return UDim2.new(1, -2 * EDGE, 1, -(3 * EDGE + wordsHeight()))
			end,
			BackgroundTransparency = 1,
			ItemPicture.still(item, { Size = UDim2.fromScale(1, 1) }),
		}),
		create("Frame")({
			Name = "Words",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -EDGE, 1, -EDGE),
			Size = function(): UDim2
				if wide() then
					return UDim2.new(1 - pictureWidth, -2 * EDGE, 1, -2 * EDGE)
				end
				return UDim2.new(1, -2 * EDGE, 0, wordsHeight())
			end,
			BackgroundTransparency = 1,
			create("UIListLayout")({
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, LINE_GAP),
			}),
			ShopStyle.text({
				Name = "ItemName",
				LayoutOrder = 1,
				Size = function(): UDim2
					return UDim2.new(1, 0, 0, name())
				end,
				Text = item.name,
				create("UITextSizeConstraint")({ MaxTextSize = if props.big then BIG_NAME else SMALL_NAME }),
			}),
			create("Frame")({
				Name = "Kind",
				LayoutOrder = 2,
				Size = function(): UDim2
					return UDim2.new(1, 0, 0, pill())
				end,
				BackgroundTransparency = 1,
				ShopStyle.row(8),
				ShopStyle.rarity(item.rarity, pill, { LayoutOrder = 1 }),
				ShopStyle.text({
					Name = "Category",
					LayoutOrder = 2,
					Size = UDim2.fromScale(0, 1),
					TextSize = 18,
					TextColor3 = ShopStyle.SOFT,
					Text = kind,
					Visible = function(): boolean
						return props.big and not wide()
					end,
				}),
			}),
			ShopStyle.text({
				Name = "CategoryLine",
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, KIND),
				TextColor3 = ShopStyle.SOFT,
				Text = kind,
				Visible = function(): boolean
					return props.big and wide()
				end,
			}),
			ActionButton.label(shop.desk, item, if props.big then 24 else 21, {
				LayoutOrder = 4,
				Size = function(): UDim2
					return UDim2.new(1, 0, 0, price())
				end,
			}),
		}),
	})
end

return ShopCard
