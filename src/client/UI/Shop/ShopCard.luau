--!strict

-- An item's card in the shop: a big picture, its name, its rarity in the rarity's own colour, and its button. Pressing
-- the card anywhere else chooses the item to look at. The chosen one has a green edge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ActionButton = require(script.Parent.ActionButton)
local ItemPicture = require(script.Parent.ItemPicture)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

-- The room along a card's edges, and between its button, its rarity and its name, in pixels.
local EDGE = 8
local GAP = 6

export type Props = {
	item: Catalogue.Item,
	order: number,
	-- A big card has bigger letters, and also says what kind of thing the item is (on a tab that mixes them).
	big: boolean,
	-- Whether the card shows as the chosen one.
	chosen: () -> boolean,
}

local function ShopCard(shop: ShopContext.Shop, props: Props): Instance
	local item = props.item
	-- The heights of the name, the rarity and the button. On a phone the whole HUD is drawn smaller, so there they are
	-- bigger, and a thumb finds the button.
	local function pick(big: number, small: number, bigPhone: number, smallPhone: number): number
		if shop.layout().column then
			return if props.big then big else small
		end
		return if props.big then bigPhone else smallPhone
	end
	local function name(): number
		return pick(27, 22, 28, 26)
	end
	local function pill(): number
		return pick(24, 23, 27, 27)
	end
	local function button(): number
		return pick(50, 46, 52, 52)
	end
	local function above(): number
		return EDGE + button() + GAP
	end
	return create("TextButton")({
		Name = item.id,
		LayoutOrder = props.order,
		AutoButtonColor = false,
		-- (A controller selects the part above the button.)
		Selectable = false,
		BackgroundColor3 = ShopStyle.CARD,
		BorderSizePixel = 0,
		Text = "",
		Activated = function()
			shop.chosen(item.id)
		end,
		ShopStyle.corner(ShopStyle.ROUND),
		ShopStyle.edge(function(): Color3
			return if props.chosen() then ShopStyle.GREEN else ShopStyle.EDGE
		end, function(): number
			return if props.chosen() then 4 else 2
		end),
		ShopStyle.shadow(8),
		create("Frame")({
			Name = "PictureRoom",
			Position = UDim2.fromOffset(EDGE, EDGE),
			Size = function(): UDim2
				return UDim2.new(1, -2 * EDGE, 1, -(EDGE + above() + pill() + 4 + name() + 4))
			end,
			BackgroundTransparency = 1,
			ItemPicture.still(item, { Size = UDim2.fromScale(1, 1) }),
		}),
		ShopStyle.text({
			Name = "ItemName",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function(): UDim2
				return UDim2.new(0.5, 0, 1, -(above() + pill() + 4))
			end,
			Size = function(): UDim2
				return UDim2.new(1, -2 * EDGE, 0, name())
			end,
			Text = item.name,
		}),
		create("Frame")({
			Name = "Kind",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function(): UDim2
				return UDim2.new(0.5, 0, 1, -above())
			end,
			Size = function(): UDim2
				return UDim2.new(1, -2 * EDGE, 0, pill())
			end,
			BackgroundTransparency = 1,
			ShopStyle.row(8),
			ShopStyle.rarity(item.rarity, pill, { LayoutOrder = 1 }),
			ShopStyle.text({
				Name = "Category",
				LayoutOrder = 2,
				Size = UDim2.fromScale(0, 1),
				TextSize = function(): number
					return pill() * 0.76
				end,
				TextColor3 = ShopStyle.SOFT,
				Text = ShopText.slotName(item.category),
				Visible = props.big,
			}),
		}),
		create("Frame")({
			Name = "Footer",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -EDGE),
			Size = function(): UDim2
				return UDim2.new(1, -2 * EDGE, 0, button())
			end,
			BackgroundTransparency = 1,
			ActionButton.new(shop.desk, item, if props.big then 25 else 22, false, shop.say, {
				Size = UDim2.fromScale(1, 1),
			}),
		}),
		ShopContext.look(shop, item, {
			Size = function(): UDim2
				return UDim2.new(1, 0, 1, -above())
			end,
		}),
	})
end

return ShopCard
