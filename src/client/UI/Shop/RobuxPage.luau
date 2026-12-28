--!strict

-- The shop's Robux tab (stage 10): the four coin bundles, the coin boost and the three exclusive cosmetics. Each button
-- shows the price Roblox has for the offer (see Prices), or "Coming soon" while it is not made on Roblox yet. Pressing a
-- price opens Roblox's own purchase prompt; the server pays what was bought, and a pop-up says so once the shop is
-- closed. The boost says how long a running boost still lasts. An exclusive is a cosmetic: its card opens its window with
-- the preview and the one button that buys it or puts it on, as everywhere in the shop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Clock = require(script.Parent.Parent.Clock)
local ActionButton = require(script.Parent.ActionButton)
local ItemPicture = require(script.Parent.ItemPicture)
local OfferModels = require(script.Parent.OfferModels)
local ShopContext = require(script.Parent.ShopContext)
local ShopIcons = require(script.Parent.ShopIcons)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create
local derive = Vide.derive

-- The room between the page's parts and between cards, in pixels.
local MARGIN = ShopStyle.SCROLL_MARGIN
local GAP = 10
local CARD_GAP = 12
-- A section's ribbon.
local RIBBON = 32
-- A coin bundle's card: the narrowest, its height without its button, and the button (taller where it is pressed with a
-- thumb).
local BUNDLE_NARROWEST = 150
local BUNDLE = 138
local BUTTON, THUMB_BUTTON = 42, 52
-- The coin boost's bar: its height, and the narrowest one that has room for how long it lasts.
local BOOST = 68
local BOOST_MINUTES_FROM = 640
-- An exclusive's card: the narrowest and its height, with the lines for what kind of thing it is and for its price.
local EXCLUSIVE_NARROWEST = 232
local EXCLUSIVE = 128
local EXCLUSIVE_KIND, EXCLUSIVE_PRICE = 19, 28

-- A crown, for the exclusives' ribbon.
local function crown(): Instance
	local parts: { Instance } = {}
	for index = -1, 1 do
		local high = if index == 0 then 0.36 else 0.44
		table.insert(
			parts,
			create("Frame")({
				Name = "Point",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + index * 0.31, high),
				Size = UDim2.fromScale(0.34, 0.34),
				Rotation = 45,
				BackgroundColor3 = ShopStyle.GOLD,
				BorderSizePixel = 0,
				ShopStyle.corner(3),
			})
		)
	end
	table.insert(
		parts,
		create("Frame")({
			Name = "Band",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.88),
			Size = UDim2.fromScale(0.96, 0.4),
			BackgroundColor3 = ShopStyle.GOLD,
			BorderSizePixel = 0,
			ShopStyle.corner(4),
		})
	)
	return create("Frame")({
		Name = "Crown",
		Size = UDim2.fromOffset(30, 28),
		BackgroundTransparency = 1,
		parts,
	})
end

-- A section's title on a navy ribbon with a slanted end, and a line to the right edge.
local function ribbon(order: number, words: string, picture: Instance, wide: number): Instance
	return create("Frame")({
		Name = `{words}Title`,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, RIBBON),
		BackgroundTransparency = 1,
		-- (A taller strip that leans over, of which only this much shows.)
		create("Frame")({
			Name = "End",
			Position = UDim2.fromOffset(wide - 40, 0),
			Size = UDim2.fromOffset(54, RIBBON),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			create("Frame")({
				Name = "Slant",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -6, 0.5, 0),
				Size = UDim2.fromOffset(40, RIBBON * 2),
				Rotation = 12,
				BackgroundColor3 = ShopStyle.NAVY,
				BorderSizePixel = 0,
			}),
		}),
		create("Frame")({
			Name = "Ribbon",
			Size = UDim2.fromOffset(wide - 8, RIBBON),
			BackgroundColor3 = ShopStyle.NAVY,
			BorderSizePixel = 0,
			ZIndex = 2,
			ShopStyle.corner(8),
			create("Frame")({
				Name = "Picture",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 8, 0.5, 0),
				Size = UDim2.fromOffset(28, 28),
				BackgroundTransparency = 1,
				picture,
			}),
			ShopStyle.text({
				Name = "Words",
				Position = UDim2.fromOffset(44, 4),
				Size = UDim2.new(1, -46, 1, -6),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = ShopStyle.WHITE,
				Headline = true,
				Text = words,
			}),
		}),
		create("Frame")({
			Name = "Line",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.new(1, -(wide + 20), 0, 2),
			BackgroundColor3 = ShopStyle.NAVY,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
		}),
	})
end

local function RobuxPage(shop: ShopContext.Shop): Instance
	local layout = shop.layout
	local function width(): number
		return layout().page.X - 2 * MARGIN
	end
	local function button(): number
		return if layout().column then BUTTON else THUMB_BUTTON
	end

	local function bundleCard(bundle: Config.CoinBundle, order: number): Instance
		return create("Frame")({
			Name = bundle.id,
			LayoutOrder = order,
			BackgroundColor3 = ShopStyle.CARD,
			BorderSizePixel = 0,
			ShopStyle.corner(ShopStyle.ROUND),
			ShopStyle.edge(ShopStyle.EDGE, 2),
			ShopStyle.shadow(8),
			create("Frame")({
				Name = "Picture",
				Position = UDim2.fromOffset(8, 4),
				Size = UDim2.new(1, -16, 0, BUNDLE - 46),
				BackgroundTransparency = 1,
				OfferModels.bundle(order),
			}),
			create("Frame")({
				Name = "Coins",
				Position = UDim2.fromOffset(4, BUNDLE - 42),
				Size = UDim2.new(1, -8, 0, 28),
				BackgroundTransparency = 1,
				ShopStyle.row(7),
				ShopStyle.amount(27, bundle.coins) :: any,
			}),
			create("Frame")({
				Name = "Footer",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -8),
				Size = function(): UDim2
					return UDim2.new(1, -16, 0, button())
				end,
				BackgroundTransparency = 1,
				ActionButton.offer("Product", bundle.productId, 21, shop.say, { Size = UDim2.fromScale(1, 1) }),
			}),
		})
	end

	-- The coin boost: how long a running one still lasts is counted on the server's clock.
	local clock = Clock.ticking(function(): boolean
		return shop.boostEndsAt() > 0
	end)
	local boostLeft = derive(function(): number
		local ends = shop.boostEndsAt()
		return if ends > 0 then math.max(0, ends - clock()) else 0
	end)
	local priceWide = 178
	local minutesWide = 150
	local function hasMinutes(): boolean
		return width() >= BOOST_MINUTES_FROM
	end
	local boostBar = create("Frame")({
		Name = "Boost",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, BOOST),
		BackgroundColor3 = ShopStyle.MINT:Lerp(ShopStyle.WHITE, 0.5),
		BorderSizePixel = 0,
		ShopStyle.corner(ShopStyle.ROUND),
		ShopStyle.edge(ShopStyle.MINT:Lerp(ShopStyle.LAGOON, 0.35), 2),
		create("Frame")({
			Name = "Picture",
			Position = UDim2.fromOffset(16, 2),
			Size = UDim2.new(0, 72, 1, -4),
			BackgroundTransparency = 1,
			OfferModels.boost(),
		}),
		ShopStyle.text({
			Name = "Title",
			Position = UDim2.fromOffset(100, 8),
			Size = function(): UDim2
				return UDim2.new(1, -(100 + priceWide + 24 + (if hasMinutes() then minutesWide else 0)), 0, 28)
			end,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = ShopText.boostTitle(),
		}),
		ShopStyle.text({
			Name = "Status",
			Position = UDim2.fromOffset(100, 39),
			Size = function(): UDim2
				return UDim2.new(1, -(100 + priceWide + 24 + (if hasMinutes() then minutesWide else 0)), 0, 19)
			end,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = function(): Color3
				return if boostLeft() > 0 then ShopStyle.WORN_INK else ShopStyle.SOFT
			end,
			Text = function(): string
				return ShopText.boostStatus(boostLeft())
			end,
		}),
		create("Frame")({
			Name = "Minutes",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(priceWide + 22), 0.5, 0),
			Size = UDim2.fromOffset(minutesWide - 14, 36),
			BackgroundTransparency = 1,
			Visible = hasMinutes,
			create("Frame")({
				Name = "Line",
				Size = UDim2.new(0, 2, 1, 0),
				BackgroundColor3 = ShopStyle.NAVY,
				BackgroundTransparency = 0.6,
				BorderSizePixel = 0,
			}),
			ShopIcons.clock(30, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.5, 0) }),
			ShopStyle.text({
				Name = "Words",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 56, 0.5, 0),
				Size = UDim2.fromOffset(0, 24),
				TextSize = 22,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = ShopText.boostMinutes(),
			}),
		}),
		create("Frame")({
			Name = "Footer",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0, priceWide, 1, -18),
			BackgroundTransparency = 1,
			ActionButton.offer("Product", Config.robux.boost.productId, 22, shop.say, { Size = UDim2.fromScale(1, 1) }),
		}),
	})

	local function exclusiveCard(item: Catalogue.Item, order: number): Instance
		local state = Vide.source(Enum.GuiState.Idle :: Enum.GuiState)
		return create("TextButton")({
			Name = item.id,
			LayoutOrder = order,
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
				return if state() == Enum.GuiState.Idle then ShopStyle.EDGE else ShopStyle.TURQUOISE
			end, function(): number
				return if state() == Enum.GuiState.Idle then 2 else 3
			end),
			ShopStyle.shadow(8),
			ItemPicture.still(item, {
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.new(0.44, -8, 1, -16),
			}),
			create("Frame")({
				Name = "Words",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 8),
				Size = UDim2.new(0.56, -16, 1, -16),
				BackgroundTransparency = 1,
				ShopStyle.text({
					Name = "ItemName",
					Size = UDim2.new(1, 0, 1, -(EXCLUSIVE_KIND + EXCLUSIVE_PRICE + 14)),
					TextWrapped = true,
					Text = item.name,
				}),
				ShopStyle.text({
					Name = "Category",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 0, 1, -(EXCLUSIVE_PRICE + 8)),
					Size = UDim2.new(1, 0, 0, EXCLUSIVE_KIND),
					TextColor3 = ShopStyle.SOFT,
					Text = ShopText.slotName(item.category),
				}),
				ActionButton.label(shop.desk, item, 21, {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, EXCLUSIVE_PRICE),
				}),
			}),
		})
	end

	-- Cards side by side, as many as fit, each `high` pixels tall.
	local function grid(
		order: number,
		name: string,
		cards: { Instance },
		narrowest: number,
		high: () -> number
	): Instance
		return create("Frame")({
			Name = name,
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			create("UIGridLayout")({
				CellSize = function(): UDim2
					local _, wide = ShopLayout.cards(width(), narrowest, CARD_GAP, #cards)
					return UDim2.fromOffset(wide, high())
				end,
				CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			cards :: any,
		})
	end

	local bundleCards: { Instance } = {}
	for order, bundle in Config.robux.coinBundles do
		table.insert(bundleCards, bundleCard(bundle, order))
	end
	local exclusiveCards: { Instance } = {}
	for order, exclusive in Config.robux.exclusives do
		local item = Catalogue.item(exclusive.item)
		if item ~= nil then
			table.insert(exclusiveCards, exclusiveCard(item, order))
		end
	end

	return ShopStyle.scroller({
		Name = "Robux",
		Size = UDim2.new(1, ShopStyle.SCROLL_BAR, 1, 0),
		create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, GAP) }),
		ribbon(1, "Coins", ShopStyle.coin(28, {}), 140),
		grid(2, "Bundles", bundleCards, BUNDLE_NARROWEST, function(): number
			return BUNDLE + button()
		end),
		boostBar,
		ribbon(4, "Exclusives", crown(), 196),
		grid(5, "ExclusiveItems", exclusiveCards, EXCLUSIVE_NARROWEST, function(): number
			return EXCLUSIVE
		end),
	})
end

return RobuxPage
