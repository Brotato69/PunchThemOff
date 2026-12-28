--!strict

-- The Featured tab: a banner of the sea with the rarest of this week's picks on it, a big card for each pick, and when
-- there are new ones. The picks are worked out again each time the tab opens, and are the same in every server all week.
-- There is no countdown: everything on these cards is for sale on the Cosmetics tab every day.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Calendar = require(ReplicatedStorage.Shared.Game.Calendar)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local ShopRules = require(ReplicatedStorage.Shared.Game.ShopRules)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ItemScenes = require(script.Parent.ItemScenes)
local ShopCard = require(script.Parent.ShopCard)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create
local derive = Vide.derive

-- The banner's height with the room under it, and the lowest page that has room for it, in pixels. (On a phone the cards
-- get that room.)
local BANNER, BANNER_GAP = 142, 12
local BANNER_FROM = 440
-- The banner's picture: its size, and how far it comes out above the banner.
local HERO = Vector2.new(230, 172)
-- The line at the bottom.
local FOOTER = 28
-- The cards: the narrowest and the tallest one gets, and the room between them.
local NARROWEST, TALLEST = 190, 330
local CARD_GAP = 14
-- On a card this many times as wide as it is tall, the picture stands beside the words.
local WIDE_FROM = 1.2
local MARGIN = ShopStyle.SCROLL_MARGIN

local SKY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 142, 240)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(142, 218, 255)),
	ColorSequenceKeypoint.new(0.51, Color3.fromRGB(26, 150, 220)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 188, 214)),
})
local FOAM = Color3.fromRGB(214, 246, 250)

-- A rounded patch, its middle at these offsets from the banner's left top corner.
local function patch(x: number, y: number, wide: number, high: number, turn: number, props: { [any]: any }): Instance
	props.AnchorPoint = Vector2.new(0.5, 0.5)
	props.Position = UDim2.fromOffset(x, y)
	props.Size = UDim2.fromOffset(wide, high)
	props.Rotation = turn
	props.BackgroundColor3 = ShopStyle.WHITE
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	return create("Frame")(props)
end

local function cloud(x: number, y: number, size: number): { Instance }
	local parts: { Instance } = {}
	for _, puff in { { -0.42, 0.12, 0.5, 0.34 }, { 0.02, -0.04, 0.6, 0.54 }, { 0.42, 0.1, 0.54, 0.38 } } do
		table.insert(
			parts,
			patch(x + puff[1] * size, y + puff[2] * size, puff[3] * size, puff[4] * size, 0, {
				Name = "Cloud",
				BackgroundTransparency = 0.18,
			})
		)
	end
	return parts
end

-- A brush stroke of white paint for the words to stand on: strips that do not quite line up.
local function stroke(x: number, y: number, wide: number, high: number): { Instance }
	local parts: { Instance } = {}
	local strips = 5
	for index = 1, strips do
		local share = (index - 0.5) / strips - 0.5
		local shift = ((index * 0.618) % 1 - 0.5) * 34
		table.insert(
			parts,
			patch(x + shift - share * 8, y + share * high, wide - math.abs(share) * 40, high / strips + 9, -3, {
				Name = "Paint",
				ZIndex = 2,
			})
		)
	end
	return parts
end

local function banner(shop: ShopContext.Shop, star: Catalogue.Item?, visible: () -> boolean): Instance
	local hero: { Instance } = {}
	if star ~= nil then
		table.insert(
			hero,
			create("Frame")({
				Name = "Hero",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -36, 1, 0),
				Size = UDim2.fromOffset(HERO.X, HERO.Y),
				BackgroundTransparency = 1,
				ZIndex = 3,
				ItemScenes.hero(star, shop.worn),
			})
		)
	end
	return create("Frame")({
		Name = "Banner",
		Size = UDim2.new(1, 0, 0, BANNER),
		BackgroundTransparency = 1,
		Visible = visible,
		create("Frame")({
			Name = "Sea",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = ShopStyle.WHITE,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			create("UIGradient")({ Rotation = 90, Color = SKY }),
			cloud(66, 34, 84),
			cloud(470, 28, 70),
			ShopStyle.wave(11, 14, 4, FOAM, { Name = "Far", Position = UDim2.fromOffset(-20, 84) }),
			ShopStyle.wave(8, 20, 7, FOAM, { Name = "Near", Position = UDim2.fromOffset(-46, 114) }),
			stroke(250, 70, 380, 78),
			ShopStyle.text({
				Name = "Words",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(250, 72),
				Size = UDim2.fromOffset(340, 74),
				Rotation = -3,
				Headline = true,
				ZIndex = 4,
				Text = "This week",
			}),
			-- (Round corners do not cut off what lies on a frame, so a thick line in the page's colour covers its corners.)
			create("Frame")({
				Name = "Corners",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 9,
				ShopStyle.corner(18),
				ShopStyle.edge(ShopStyle.CREAM, 8),
			}),
		}),
		hero,
	})
end

local function WeekPage(shop: ShopContext.Shop): Instance
	local layout = shop.layout
	local week = Calendar.weekOf(Workspace:GetServerTimeNow())
	local picks = Cosmetics.featured(week, Config.shop.featuredCount)
	local function hasBanner(): boolean
		return layout().page.Y >= BANNER_FROM
	end
	local function top(): number
		return if hasBanner() then BANNER + BANNER_GAP - MARGIN else 0
	end
	local cell = derive(function(): UDim2
		local page = layout().page
		local _, wide = ShopLayout.cards(page.X - 2 * MARGIN, NARROWEST, CARD_GAP, #picks)
		return UDim2.fromOffset(wide, math.min(TALLEST, page.Y - top() - FOOTER - 2 * MARGIN))
	end)

	local function isWide(): boolean
		local size = cell()
		return size.X.Offset > WIDE_FROM * size.Y.Offset
	end

	local cards: { Instance } = {}
	for order, item in picks do
		table.insert(
			cards,
			ShopCard(shop, {
				item = item,
				order = order,
				big = true,
				wide = isWide,
				chosen = function(): boolean
					return shop.chosen() == item.id
				end,
			})
		)
	end
	local function line(order: number): Instance
		return create("Frame")({
			Name = "Line",
			LayoutOrder = order,
			Size = UDim2.new(0.27, 0, 0, 2),
			BackgroundColor3 = ShopStyle.NAVY,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
		})
	end

	return create("Frame")({
		Name = "Week",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		banner(shop, ShopRules.star(picks), hasBanner),
		ShopStyle.scroller({
			Name = "Items",
			Position = function(): UDim2
				return UDim2.fromOffset(0, top())
			end,
			Size = function(): UDim2
				return UDim2.new(1, ShopStyle.SCROLL_BAR, 1, -top() - FOOTER)
			end,
			create("UIGridLayout")({
				CellSize = cell,
				CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			cards,
		}),
		create("Frame")({
			Name = "Footer",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 2),
			Size = UDim2.new(1, 0, 0, FOOTER - 4),
			BackgroundTransparency = 1,
			ShopStyle.row(18),
			line(1),
			ShopStyle.text({
				Name = "NewPicks",
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, 22),
				TextSize = 20,
				Text = ShopText.NEW_PICKS,
			}),
			line(3),
		}),
	})
end

return WeekPage
