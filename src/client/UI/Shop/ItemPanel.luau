--!strict

-- Everything about the chosen item: its moving preview on a stage, its name and rarity, that it is only for looks (or
-- how many coins the player is short of it), and its button with "Buy" and the price. It stands beside a category's
-- cards, with the preview on top; or it lies in a window over the cards, with the preview on the left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopRules = require(ReplicatedStorage.Shared.Game.ShopRules)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ActionButton = require(script.Parent.ActionButton)
local ItemPicture = require(script.Parent.ItemPicture)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

local ItemPanel = {}

-- How tall the pill with the rarity is, in pixels.
local function pill(): number
	return 26
end

-- "Cosmetic only", or how many coins the player is short.
local function words(shop: ShopContext.Shop, item: Catalogue.Item): () -> string
	return function(): string
		local short = if shop.desk.action(item) == "TooPoor"
			then ShopRules.short(shop.desk.coins(), Catalogue.price(item) or 0)
			else 0
		return if short > 0 then ShopText.short(short) else ShopText.COSMETIC_ONLY
	end
end

local function wordsColor(shop: ShopContext.Shop, item: Catalogue.Item): () -> Color3
	return function(): Color3
		return if shop.desk.action(item) == "TooPoor" then ShopStyle.WARNING else ShopStyle.SOFT
	end
end

-- The panel beside the cards. It fills its parent. (On a phone it is short: there everything is closer together, and the
-- rarity lies on the picture, so the preview stays big.)
function ItemPanel.beside(shop: ShopContext.Shop, item: Catalogue.Item): Instance
	local function short(): boolean
		return not shop.layout().column
	end
	local function pick(tall: number, low: number): number
		return if short() then low else tall
	end
	-- How high above the bottom each part ends, from the button up.
	local function button(): number
		return pick(58, 54)
	end
	local function wordsUp(): number
		return button() + pick(12, 6)
	end
	local function rarityUp(): number
		return wordsUp() + pick(22, 19) + pick(8, 0)
	end
	local function nameUp(): number
		return rarityUp() + pick(26 + 6, 2)
	end
	return create("Frame")({
		Name = "Chosen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ItemPicture.moving(item, shop.worn, shop.previewing, {
			Name = "Stage",
			Size = function(): UDim2
				return UDim2.new(1, 0, 1, -(nameUp() + pick(34 + 10, 26 + 4)))
			end,
		}),
		ShopStyle.text({
			Name = "ItemName",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function(): UDim2
				return UDim2.new(0.5, 0, 1, -nameUp())
			end,
			Size = function(): UDim2
				return UDim2.new(1, -8, 0, pick(34, 26))
			end,
			Text = item.name,
		}),
		ShopStyle.rarity(item.rarity, pill, {
			AnchorPoint = function(): Vector2
				return if short() then Vector2.zero else Vector2.new(0.5, 1)
			end,
			Position = function(): UDim2
				return if short() then UDim2.fromOffset(8, 8) else UDim2.new(0.5, 0, 1, -rarityUp())
			end,
			ZIndex = 5,
		}),
		ShopStyle.text({
			Name = "Words",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function(): UDim2
				return UDim2.new(0.5, 0, 1, -wordsUp())
			end,
			Size = function(): UDim2
				return UDim2.new(1, -8, 0, pick(22, 19))
			end,
			TextColor3 = wordsColor(shop, item),
			Text = words(shop, item),
		}),
		create("Frame")({
			Name = "Footer",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = function(): UDim2
				return UDim2.new(1, 0, 0, button())
			end,
			BackgroundTransparency = 1,
			ActionButton.new(shop.desk, item, 28, true, shop.say, { Size = UDim2.fromScale(1, 1) }),
		}),
	})
end

-- The same in a window over the cards. It fills its parent.
function ItemPanel.over(shop: ShopContext.Shop, item: Catalogue.Item): Instance
	return create("Frame")({
		Name = "Chosen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ItemPicture.moving(item, shop.worn, shop.previewing, {
			Name = "Stage",
			Size = UDim2.fromScale(0.48, 1),
		}),
		create("Frame")({
			Name = "Words",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.52, -16, 1, 0),
			BackgroundTransparency = 1,
			-- (The window's cross is in the corner above the name.)
			ShopStyle.text({
				Name = "ItemName",
				Position = UDim2.fromOffset(0, 42),
				Size = UDim2.new(1, 0, 0, 36),
				Text = item.name,
			}),
			create("Frame")({
				Name = "Kind",
				Position = UDim2.fromOffset(0, 86),
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundTransparency = 1,
				ShopStyle.row(10),
				ShopStyle.rarity(item.rarity, pill, { LayoutOrder = 1 }),
				ShopStyle.text({
					Name = "Category",
					LayoutOrder = 2,
					Size = UDim2.fromOffset(0, 26),
					TextSize = 20,
					TextColor3 = ShopStyle.SOFT,
					Text = ShopText.slotName(item.category),
				}),
			}),
			ShopStyle.text({
				Name = "Words",
				Position = UDim2.fromOffset(0, 122),
				Size = UDim2.new(1, 0, 0, 22),
				TextColor3 = wordsColor(shop, item),
				Text = words(shop, item),
			}),
			create("Frame")({
				Name = "Footer",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, 58),
				BackgroundTransparency = 1,
				ActionButton.new(shop.desk, item, 27, true, shop.say, { Size = UDim2.fromScale(1, 1) }),
			}),
		}),
	})
end

return ItemPanel
