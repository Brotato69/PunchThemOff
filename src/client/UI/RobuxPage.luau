--!strict

-- The shop's Robux tab (stage 10): the four coin bundles (the 8,000 one with a "Best seller" ribbon), the coin boost
-- and the three exclusive cosmetics. Each button shows the price Roblox has for the offer (see Prices), or "Coming soon"
-- while it is not made on Roblox yet. Pressing a price opens Roblox's purchase prompt; the server pays what was bought,
-- and a pop-up says so once the shop is closed. The boost says how long a running boost still lasts, and an exclusive
-- the player owns says Equip or Equipped, as in the coin shop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Prices = require(script.Parent.Parent.Shop.Prices)
local ShopActions = require(script.Parent.Parent.Shop.ShopActions)
local Clock = require(script.Parent.Clock)
local ItemCard = require(script.Parent.ItemCard)
local OfferArt = require(script.Parent.OfferArt)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

-- The height of a section's title, and the room between cards and between rows of cards, in pixels.
local SECTION_TITLE = 30
local CARD_GAP = 10
local ROW_GAP = 12
-- A coin bundle's card is an item card's size: the picture's top and size, and the button at the bottom.
local PICTURE_TOP = 12
local PICTURE = 92
local FOOTER_HEIGHT = 34
-- The coin boost's bar: its height, its badge and its price button.
local BOOST_HEIGHT = 104
local BOOST_BADGE = 72
local PRICE_BUTTON = Vector2.new(160, 46)

export type Props = {
	profile: () -> PlayerProfile.View?,
	-- Whether the tab shows (the shop is open on it).
	visible: () -> boolean,
	-- How far below the top of the shop's room the tab starts (under the shop's tabs), in pixels.
	top: number,
	-- Shows a few words on the shop's message line.
	say: (words: string) -> (),
	-- Puts on an exclusive the player owns.
	equip: (item: Catalogue.Item) -> (),
}

local function sectionTitle(order: number, words: string): Instance
	return Style.text({
		Name = `{(string.gsub(words, " ", ""))}Title`,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, SECTION_TITLE),
		TextXAlignment = Enum.TextXAlignment.Left,
		Comic = true,
		StrokeThickness = 2.5,
		Text = words,
	})
end

-- A row of cards, as many side by side as fit.
local function row(order: number, name: string, cards: { Instance }): Instance
	return create("Frame")({
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		create("UIGridLayout")({
			CellSize = UDim2.fromOffset(ItemCard.SIZE.X, ItemCard.SIZE.Y),
			CellPadding = UDim2.fromOffset(CARD_GAP, ROW_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		cards,
	})
end

local function RobuxPage(props: Props): Instance
	-- Roblox is asked for the prices once the tab has been opened, not when the game starts.
	local opened = source(false)
	Vide.effect(function()
		if props.visible() then
			opened(true)
		end
	end)
	local function priceOf(kind: Offers.Kind, id: number): () -> Offers.Price
		return function(): Offers.Price
			return if opened() then Prices.of(kind, id) else "Asking"
		end
	end

	-- A green button with the offer's price (grey while it cannot be bought yet) that opens Roblox's purchase prompt.
	-- `layout` says where it goes.
	local function priceButton(
		kind: Offers.Kind,
		id: number,
		price: () -> Offers.Price,
		layout: { [any]: any }
	): Instance
		layout.Name = layout.Name or "Price"
		layout.BackgroundColor3 = function(): Color3
			local now = price()
			return if now == "Soon" or now == "Asking" then Style.GREY else Style.GREEN
		end
		layout.Text = function(): string
			return ShopText.robuxPrice(price())
		end
		layout.Activated = function()
			if price() == "Soon" or not ShopActions.buyWithRobux(kind, id) then
				props.say(ShopText.COMING_SOON)
			end
		end
		return Style.button(layout)
	end

	local function bundleCard(bundle: Config.CoinBundle, order: number): Instance
		local children: { Instance } = {
			Style.corner(12),
			Style.edge(3),
			Style.shade(),
			create("Frame")({
				Name = "Glow",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, PICTURE_TOP),
				Size = UDim2.fromOffset(PICTURE, PICTURE),
				BackgroundColor3 = Style.YELLOW,
				BackgroundTransparency = 0.6,
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			}),
			create("Frame")({
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, PICTURE_TOP + 6),
				Size = UDim2.fromOffset(PICTURE - 12, PICTURE - 12),
				BackgroundTransparency = 1,
				-- More coins in the pile for a bigger bundle: two to five.
				OfferArt.coins(PICTURE - 12, order + 1),
			}),
			Style.text({
				Name = "Amount",
				Position = UDim2.fromOffset(6, PICTURE_TOP + PICTURE + 4),
				Size = UDim2.new(1, -12, 0, 22),
				StrokeThickness = 1.5,
				Text = ShopText.bundleName(bundle.coins),
			}),
			create("Frame")({
				Name = "Footer",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -8),
				Size = UDim2.new(1, -16, 0, FOOTER_HEIGHT),
				BackgroundTransparency = 1,
				priceButton("Product", bundle.productId, priceOf("Product", bundle.productId), {
					Size = UDim2.fromScale(1, 1),
				}),
			}),
		}
		if bundle.bestSeller == true then
			-- A red ribbon on the top right corner, a little tilted.
			table.insert(
				children,
				Style.panel({
					Name = "BestSeller",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromOffset(ItemCard.SIZE.X + 6, -12),
					Size = UDim2.fromOffset(96, 22),
					Rotation = 8,
					BackgroundColor3 = Style.RED,
					Radius = 11,
					EdgeThickness = 2,
					ZIndex = 2,
					Style.text({
						Position = UDim2.fromOffset(6, 3),
						Size = UDim2.new(1, -12, 1, -6),
						Comic = true,
						StrokeThickness = 1.5,
						ZIndex = 2,
						Text = "Best seller",
					}),
				})
			)
		end
		return create("Frame")({
			Name = bundle.id,
			LayoutOrder = order,
			Size = UDim2.fromOffset(ItemCard.SIZE.X, ItemCard.SIZE.Y),
			BackgroundColor3 = Style.GOLD:Lerp(Style.PANEL, 0.72),
			BorderSizePixel = 0,
			children,
		})
	end

	-- The coin boost: how long a running one still lasts, counted on the server's clock while the tab shows.
	local boostEndsAt = derive(function(): number
		local view = props.profile()
		return if view ~= nil then view.boostEndsAt else 0
	end)
	local clock = Clock.ticking(function(): boolean
		return props.visible() and boostEndsAt() > 0
	end)
	local boostLeft = derive(function(): number
		local ends = boostEndsAt()
		return if ends > 0 then math.max(0, ends - clock()) else 0
	end)
	local textLeft = BOOST_BADGE + 28
	local textWidth = -(textLeft + PRICE_BUTTON.X + 28)
	local boostProduct = Config.robux.boost.productId
	local boostBar = Style.panel({
		Name = "Boost",
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, BOOST_HEIGHT),
		BackgroundColor3 = Style.ORANGE:Lerp(Style.PANEL, 0.6),
		Radius = 14,
		create("Frame")({
			Name = "Badge",
			Position = UDim2.fromOffset(14, (BOOST_HEIGHT - BOOST_BADGE) / 2),
			Size = UDim2.fromOffset(BOOST_BADGE, BOOST_BADGE),
			BackgroundTransparency = 1,
			OfferArt.boost(BOOST_BADGE),
		}),
		Style.text({
			Name = "Title",
			Position = UDim2.fromOffset(textLeft, 10),
			Size = UDim2.new(1, textWidth, 0, 32),
			TextXAlignment = Enum.TextXAlignment.Left,
			Comic = true,
			StrokeThickness = 2.5,
			Text = ShopText.boostName(),
		}),
		Style.text({
			Name = "Status",
			Position = UDim2.fromOffset(textLeft, 46),
			Size = UDim2.new(1, textWidth, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 1.5,
			TextColor3 = function(): Color3
				return if boostLeft() > 0 then Style.YELLOW else Style.WHITE
			end,
			Text = function(): string
				return ShopText.boostStatus(boostLeft())
			end,
		}),
		Style.text({
			Name = "More",
			Position = UDim2.fromOffset(textLeft, 72),
			Size = UDim2.new(1, textWidth, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 1.5,
			Text = ShopText.boostMore(),
		}),
		priceButton("Product", boostProduct, priceOf("Product", boostProduct), {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.fromOffset(PRICE_BUTTON.X, PRICE_BUTTON.Y),
		}),
	})

	-- An exclusive: its price until the player owns it, then Equip or Equipped.
	local function exclusiveCard(exclusive: Config.Exclusive, order: number): Instance?
		local item = Catalogue.item(exclusive.item)
		if item == nil then
			return nil
		end
		local state = derive(function(): string
			local view = props.profile()
			if view == nil or not Cosmetics.owns(view.locker, item.id) then
				return "Buy"
			end
			return if view.locker.equipped[item.category] == item.id then "Equipped" else "Equip"
		end)
		return ItemCard.new({
			item = item,
			layoutOrder = function(): number
				return order
			end,
			footer = create("Frame")({
				Name = "Actions",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				priceButton("Pass", exclusive.passId, priceOf("Pass", exclusive.passId), {
					Size = UDim2.fromScale(1, 1),
					Visible = function(): boolean
						return state() == "Buy"
					end,
				}),
				Style.button({
					Name = "Equip",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = function(): Color3
						return if state() == "Equip" then Style.BLUE else Style.GOLD
					end,
					Text = state,
					Visible = function(): boolean
						return state() ~= "Buy"
					end,
					Activated = function()
						if state() == "Equip" then
							props.equip(item)
						end
					end,
				}),
			}),
		})
	end

	local bundleCards: { Instance } = {}
	for order, bundle in Config.robux.coinBundles do
		table.insert(bundleCards, bundleCard(bundle, order))
	end
	local exclusiveCards: { Instance } = {}
	for order, exclusive in Config.robux.exclusives do
		local card = exclusiveCard(exclusive, order)
		if card ~= nil then
			table.insert(exclusiveCards, card)
		end
	end

	return create("ScrollingFrame")({
		Name = "Robux",
		Position = UDim2.fromOffset(0, props.top),
		Size = UDim2.new(1, 0, 1, -props.top),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = props.visible,
		create("UIPadding")({
			PaddingTop = UDim.new(0, 2),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 14),
			PaddingBottom = UDim.new(0, 8),
		}),
		create("UIListLayout")({
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		sectionTitle(1, "Coins"),
		row(2, "Bundles", bundleCards),
		sectionTitle(3, "Coin boost"),
		boostBar,
		sectionTitle(5, "Exclusives"),
		row(6, "ExclusiveItems", exclusiveCards),
	})
end

return RobuxPage
