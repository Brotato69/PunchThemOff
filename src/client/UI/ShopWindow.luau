--!strict

-- The shop: a surf shop in the owner's Glove Bay look, with three tabs (the owner's UI and shop update of 28 Dec 2026).
-- Featured has this week's picks, Cosmetics everything sold for coins (with a filter for one category), and Robux the
-- coin bundles, the coin boost and the exclusives.
--
-- Pressing a cosmetic's card opens its window over the shop, on every screen: the moving preview, and the one button that
-- buys it or puts it on. An expensive item asks first. Coin bundles and the coin boost have their price on their card,
-- which opens Roblox's own purchase prompt.
--
-- The server decides every purchase (see CosmeticsService, Receipts and GamePasses) and puts a bought item on at once;
-- the window only asks and shows the answer (see ShopDesk). A page is made when its tab opens and thrown away when it
-- closes, so nothing of the shop is kept or moves while it is shut. The shop closes when the player's match starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ShopDesk = require(ReplicatedStorage.Shared.Game.ShopDesk)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local UiNavigation = require(ReplicatedStorage.Shared.Game.UiNavigation)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ShopActions = require(script.Parent.Parent.Shop.ShopActions)
local MenuWindow = require(script.Parent.MenuWindow)
local BuyQuestion = require(script.Parent.Shop.BuyQuestion)
local CosmeticsPage = require(script.Parent.Shop.CosmeticsPage)
local Filter = require(script.Parent.Shop.Filter)
local ItemPanel = require(script.Parent.Shop.ItemPanel)
local OfferModels = require(script.Parent.Shop.OfferModels)
local Overlay = require(script.Parent.Shop.Overlay)
local RobuxPage = require(script.Parent.Shop.RobuxPage)
local ShopContext = require(script.Parent.Shop.ShopContext)
local ShopNav = require(script.Parent.Shop.ShopNav)
local ShopStyle = require(script.Parent.Shop.ShopStyle)
local WeekPage = require(script.Parent.Shop.WeekPage)

local create = Vide.create
local derive = Vide.derive

-- The window pops in: it starts this much smaller and grows to its size.
local POP_SCALE = 0.85
-- The small window with the chosen item: its largest size. And the room every small window leaves around it in the shop.
local ITEM_WINDOW = Vector2.new(590, 320)
local OVERLAY_EDGE = Vector2.new(24, 20)
-- Where the tabs lie in a strip: how wide the filter's button beside them is (its place is kept free on every tab, so the
-- tabs stay where they are), and the room to the window's edge.
local FILTER_WIDTH, STRIP_EDGE = 210, 10
-- The room the title bar keeps free for the palm island at its left and for the coins and the cross at its right, where
-- the tabs stand in a column; and the size of the shop's name there, between two waves, in pixels.
local TITLE_LEFT, TITLE_RIGHT = 104, 300
local TITLE = Vector2.new(334, 46)
local TITLE_WAVE = 66

local ShopWindow = {}

-- The tabs. (A category instead of a tab opens Cosmetics with only that category, see UiNavigation.)
ShopWindow.PICKS = UiNavigation.PICKS
ShopWindow.COSMETICS = UiNavigation.COSMETICS
ShopWindow.ROBUX = UiNavigation.ROBUX

export type Props = {
	profile: () -> PlayerProfile.View?,
	visible: () -> boolean,
	-- The tab: PICKS, COSMETICS, ROBUX or a category filter; and the item being viewed ("" for none). The Locker can
	-- open the shop on an item's tab with the item chosen.
	tab: Vide.Source<string>,
	chosen: Vide.Source<string>,
	-- The size of the screen in the HUD's units (see ShopLayout).
	area: () -> Vector2,
	onClose: () -> (),
}

-- The title bar: a palm island, the shop's name between two waves, the player's coins and the cross. On a
-- phone the name makes room for the message while one shows (`talking`).
local function header(
	props: Props,
	layout: () -> ShopLayout.Layout,
	coins: () -> number,
	talking: () -> boolean
): Instance
	local function big(large: number, small: number): number
		return if layout().column then large else small
	end
	local function named(): boolean
		return layout().column or not talking()
	end
	return create("Frame")({
		Name = "Header",
		Size = function(): UDim2
			return UDim2.new(1, 0, 0, layout().header)
		end,
		BackgroundColor3 = ShopStyle.NAVY,
		BorderSizePixel = 0,
		ZIndex = 2,
		ShopStyle.corner(ShopStyle.WINDOW_ROUND),
		-- (The bar is round at its top corners only.)
		create("Frame")({
			Name = "Square",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, ShopStyle.WINDOW_ROUND),
			BackgroundColor3 = ShopStyle.NAVY,
			BorderSizePixel = 0,
		}),
		create("Frame")({
			Name = "Island",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 16, 0.5, 0),
			Size = function(): UDim2
				local size = big(74, 54)
				return UDim2.fromOffset(size, size)
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Visible = named,
			OfferModels.island(),
		}),
		create("Frame")({
			Name = "Title",
			Position = function(): UDim2
				return UDim2.fromOffset(big(TITLE_LEFT, 80), 0)
			end,
			Size = function(): UDim2
				return UDim2.new(1, -(big(TITLE_LEFT, 80) + big(TITLE_RIGHT, 262)), 1, 0)
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Visible = named,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = function(): Enum.HorizontalAlignment
					return if layout().column then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
				end,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 16),
			}),
			ShopStyle.wave(2, 16, 5, ShopStyle.TURQUOISE, {
				LayoutOrder = 1,
				Size = UDim2.fromOffset(TITLE_WAVE, 16),
				Visible = function(): boolean
					return layout().column
				end,
			}),
			ShopStyle.text({
				Name = "Words",
				LayoutOrder = 2,
				Size = function(): UDim2
					local now = layout()
					if not now.column then
						return UDim2.new(1, 0, 0, 34)
					end
					local room = now.size.X - TITLE_LEFT - TITLE_RIGHT - 2 * (TITLE_WAVE + 16)
					return UDim2.fromOffset(math.min(TITLE.X, room), TITLE.Y)
				end,
				TextXAlignment = function(): Enum.TextXAlignment
					return if layout().column then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
				end,
				TextColor3 = ShopStyle.WHITE,
				Headline = true,
				Text = "Glove Bay Shop",
			}),
			ShopStyle.wave(2, 16, 5, ShopStyle.TURQUOISE, {
				LayoutOrder = 3,
				Size = UDim2.fromOffset(TITLE_WAVE, 16),
				Visible = function(): boolean
					return layout().column
				end,
			}),
		}),
		create("Frame")({
			Name = "Coins",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = function(): UDim2
				return UDim2.new(1, -big(94, 78), 0.5, 0)
			end,
			Size = function(): UDim2
				return UDim2.fromOffset(big(196, 176), big(46, 42))
			end,
			BackgroundColor3 = ShopStyle.INK,
			BorderSizePixel = 0,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			ShopStyle.edge(ShopStyle.GOLD, 2.5),
			ShopStyle.coin(30, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) }),
			ShopStyle.text({
				Name = "Amount",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 46, 0.5, 0),
				Size = UDim2.new(1, -56, 0, 26),
				TextColor3 = ShopStyle.WHITE,
				Text = function(): string
					return HudText.number(coins())
				end,
			}),
		}),
		create("Frame")({
			Name = "Line",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -80, 0.5, 0),
			Size = UDim2.new(0, 2, 0.6, 0),
			BackgroundColor3 = ShopStyle.WHITE,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			ZIndex = 2,
			Visible = function(): boolean
				return layout().column
			end,
		}),
		ShopStyle.button({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = function(): UDim2
				return UDim2.new(1, -big(14, 10), 0.5, 0)
			end,
			Size = function(): UDim2
				return UDim2.fromOffset(big(54, 56), big(54, 48))
			end,
			Color = ShopStyle.RED,
			ZIndex = 2,
			Activated = props.onClose,
			ShopStyle.sign("Cross", 28, 8),
		}),
	})
end

function ShopWindow.new(props: Props): Instance
	local message, say = MenuWindow.messages()
	local layout = derive(function(): ShopLayout.Layout
		return ShopLayout.of(props.area())
	end)
	local desk = ShopDesk.new({
		source = Vide.source,
		profile = props.profile,
		buy = ShopActions.buy,
		equip = ShopActions.equip,
		say = say,
	})

	-- What the player wears in each slot, for the previews (they are only made again when this changes).
	local wearing: { [string]: () -> string } = {}
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		wearing[category] = derive(function(): string
			local view = props.profile()
			return if view ~= nil
				then view.locker.equipped[category] or Catalogue.default(category)
				else Catalogue.default(category)
		end)
	end

	local shop: ShopContext.Shop = {
		desk = desk,
		layout = layout,
		chosen = props.chosen,
		worn = function(category: Catalogue.Category): string
			return wearing[category]()
		end,
		previewing = function(): boolean
			return desk.asking() == nil
		end,
		boostEndsAt = derive(function(): number
			local view = props.profile()
			return if view ~= nil then view.boostEndsAt else 0
		end),
		say = say,
	}

	-- The open tab, where a category counts as Cosmetics; and whether the filter's window is open.
	local filterOpen = Vide.source(false)
	local mainTab = derive(function(): string
		return UiNavigation.section(props.tab())
	end)
	local function choose(tab: string)
		filterOpen(false)
		props.chosen("")
		desk.cancel()
		props.tab(tab)
	end
	local pages: { [string]: () -> Instance } = {
		[ShopWindow.PICKS] = function(): Instance
			return WeekPage(shop)
		end,
		[ShopWindow.COSMETICS] = function(): Instance
			return CosmeticsPage(shop, props.tab, function()
				filterOpen(true)
			end)
		end,
		[ShopWindow.ROBUX] = function(): Instance
			return RobuxPage(shop)
		end,
	}
	local tabs: { ShopNav.Tab } = {
		{ id = ShopWindow.PICKS, name = "Featured" },
		{ id = ShopWindow.COSMETICS, name = "Cosmetics" },
		{ id = ShopWindow.ROBUX, name = "Robux" },
	}

	local page = derive(function(): string
		return if props.visible() then mainTab() else ""
	end)
	-- The item whose window is open: the chosen one, if the open tab sells it.
	local over = derive(function(): Catalogue.Item?
		if page() == "" then
			return nil
		end
		local item = Catalogue.item(props.chosen())
		if item == nil then
			return nil
		end
		if page() == ShopWindow.ROBUX then
			return if item.source == "Robux" then item else nil
		end
		local filtered = UiNavigation.filter(props.tab())
		if item.source ~= "Shop" or (filtered ~= nil and filtered ~= item.category) then
			return nil
		end
		return item
	end)
	-- The filter's window closes with its tab.
	Vide.effect(function()
		if page() ~= ShopWindow.COSMETICS then
			filterOpen(false)
		end
	end)
	local function overlayRoom(): Vector2
		return layout().size - OVERLAY_EDGE
	end

	-- For the analytics: that the shop opened, which parts and items the player looked at, and whether they closed it
	-- without looking at any. The server counts each once per visit, and trusts none of it for anything else.
	local wasOpen = false
	local didPreview = false
	local lastTab = ""
	local lastItem = ""
	Vide.effect(function()
		local visible = props.visible()
		if not visible then
			if wasOpen and not didPreview then
				Net.shopUi:fire("ShopClosedWithoutPreview", "")
			end
			wasOpen = false
			return
		end
		if not wasOpen then
			didPreview = false
			lastTab = ""
			lastItem = ""
			Net.shopUi:fire("ShopOpened", "")
		end
		wasOpen = true
		local tab = props.tab()
		local section = if UiNavigation.filter(tab) ~= nil then tab else mainTab()
		if section ~= lastTab then
			lastTab = section
			Net.shopUi:fire("ShopSectionViewed", section)
		end
		local item = over()
		local id = if item ~= nil then item.id else ""
		if id ~= "" and id ~= lastItem then
			didPreview = true
			Net.shopUi:fire("ShopItemPreviewed", id)
		end
		lastItem = id
	end)

	-- What the player was looking at, and a question left open, are forgotten when the shop closes.
	Vide.effect(function()
		if not props.visible() then
			props.chosen("")
			desk.close()
		end
	end)

	local pop = create("UIScale")({ Scale = 1 }) :: UIScale
	Vide.effect(function()
		if props.visible() then
			pop.Scale = POP_SCALE
			TweenService
				:Create(pop, TweenInfo.new(MenuWindow.POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1,
				})
				:Play()
		end
	end)

	-- Whether a message shows: not while the question before a purchase is open.
	local talking = derive(function(): boolean
		return message() ~= "" and desk.asking() == nil
	end)

	local function stripWidth(): number
		return layout().size.X - FILTER_WIDTH - STRIP_EDGE
	end
	local nav = create("Frame")({
		Name = "Nav",
		Position = function(): UDim2
			return UDim2.fromOffset(0, layout().header)
		end,
		Size = function(): UDim2
			local now = layout()
			if now.column then
				return UDim2.new(0, now.tabs, 1, -now.header)
			end
			return UDim2.fromOffset(stripWidth(), now.tabs)
		end,
		BackgroundTransparency = 1,
		ShopNav({
			tabs = tabs,
			open = mainTab,
			choose = choose,
			layout = layout,
			width = stripWidth,
		}),
	})

	return create("Frame")({
		Name = "ShopWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function(): UDim2
			return UDim2.new(0.5, 0, 0, layout().middle)
		end,
		Size = function(): UDim2
			local size = layout().size
			return UDim2.fromOffset(size.X, size.Y)
		end,
		-- (A press on the window itself stays in it, instead of punching in the lobby behind it; and a controller's
		-- selection stays in it, instead of walking on to the HUD's buttons.)
		Active = true,
		SelectionGroup = true,
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
		BackgroundColor3 = ShopStyle.TURQUOISE,
		BorderSizePixel = 0,
		Visible = props.visible,
		ZIndex = 5,
		pop :: Instance,
		ShopStyle.corner(ShopStyle.WINDOW_ROUND),
		ShopStyle.edge(ShopStyle.NAVY, 4),
		ShopStyle.shadow(30),
		header(props, layout, desk.coins, talking),
		nav,
		create("Frame")({
			Name = "Page",
			Position = function(): UDim2
				local now = layout()
				return if now.column
					then UDim2.fromOffset(now.tabs, now.header)
					else UDim2.fromOffset(now.margin, now.header + now.tabs)
			end,
			Size = function(): UDim2
				local now = layout()
				return UDim2.fromOffset(now.page.X + 2 * now.padding, now.page.Y + 2 * now.padding)
			end,
			BackgroundColor3 = ShopStyle.CREAM,
			BorderSizePixel = 0,
			ZIndex = 3,
			ShopStyle.corner(18),
			create("Frame")({
				Name = "Room",
				Position = function(): UDim2
					local padding = layout().padding
					return UDim2.fromOffset(padding, padding)
				end,
				Size = function(): UDim2
					local size = layout().page
					return UDim2.fromOffset(size.X, size.Y)
				end,
				BackgroundTransparency = 1,
				Vide.switch(page)(pages :: any) :: any,
			}),
		}),
		-- Two hibiscus flowers on the window's bottom corners, where the screen is big enough.
		ShopStyle.flower(66, ShopStyle.CORAL:Lerp(ShopStyle.RED, 0.45), {
			Position = UDim2.new(0, 20, 1, -18),
			Rotation = 8,
			ZIndex = 4,
			Visible = function(): boolean
				return layout().column
			end,
		}),
		ShopStyle.flower(52, ShopStyle.GOLD, {
			Position = UDim2.new(1, -2, 1, -2),
			Rotation = 190,
			ZIndex = 4,
			Visible = function(): boolean
				return layout().column
			end,
		}),
		-- On a phone the filter's button stands beside the tabs, where Cosmetics is open.
		Filter.button(props.tab, function()
			filterOpen(true)
		end, {
			AnchorPoint = Vector2.new(1, 0),
			Position = function(): UDim2
				local now = layout()
				return UDim2.new(1, -STRIP_EDGE, 0, now.header + 5)
			end,
			Size = function(): UDim2
				return UDim2.fromOffset(FILTER_WIDTH, math.max(0, layout().tabs - 10))
			end,
			ZIndex = 2,
			Visible = function(): boolean
				return not layout().column and mainTab() == ShopWindow.COSMETICS
			end,
		}),
		Vide.switch(function(): boolean
			return page() == ShopWindow.COSMETICS and filterOpen()
		end)({
			[true] = function(): Instance
				return Filter.window({
					tab = props.tab,
					room = overlayRoom,
					choose = choose,
					close = function()
						filterOpen(false)
					end,
				})
			end,
		}) :: any,
		ShopContext.each(over, function(item: Catalogue.Item): Instance
			return Overlay({
				name = "ItemWindow",
				size = function(): Vector2
					return ITEM_WINDOW:Min(overlayRoom())
				end,
				layer = 20,
				onCancel = function()
					props.chosen("")
				end,
				first = "CloseItem",
				content = {
					create("Frame")({
						Name = "Room",
						Position = UDim2.fromOffset(16, 16),
						Size = UDim2.new(1, -32, 1, -32),
						BackgroundTransparency = 1,
						ItemPanel(shop, item),
					}),
					ShopStyle.button({
						Name = "CloseItem",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -12, 0, 12),
						Size = UDim2.fromOffset(46, 42),
						Color = ShopStyle.RED,
						Radius = 12,
						ZIndex = 3,
						Activated = function()
							props.chosen("")
						end,
						ShopStyle.sign("Cross", 22, 7),
					}),
				},
			})
		end),
		ShopContext.each(desk.asking, function(item: Catalogue.Item): Instance
			return BuyQuestion(shop, item)
		end),
		-- A short message: at the bottom, or on a phone (where the item's button is there) over the shop's name.
		create("Frame")({
			Name = "Message",
			AnchorPoint = function(): Vector2
				return if layout().column then Vector2.new(0.5, 1) else Vector2.new(0, 0.5)
			end,
			Position = function(): UDim2
				local now = layout()
				return if now.column then UDim2.new(0.5, 0, 1, -18) else UDim2.fromOffset(12, now.header / 2)
			end,
			Size = UDim2.fromOffset(0, 44),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = ShopStyle.NAVY,
			BorderSizePixel = 0,
			ZIndex = 40,
			Visible = talking,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			ShopStyle.edge(ShopStyle.CREAM, 2.5),
			ShopStyle.shadow(12),
			create("UIPadding")({ PaddingLeft = UDim.new(0, 24), PaddingRight = UDim.new(0, 24) }),
			ShopStyle.text({
				Name = "Words",
				Size = UDim2.fromScale(0, 1),
				TextSize = 22,
				TextColor3 = ShopStyle.WHITE,
				Text = message,
			}),
		}),
	})
end

return ShopWindow
