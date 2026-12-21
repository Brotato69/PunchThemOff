--!strict

-- The shop (stage 8): every cosmetic sold for coins, a tab per category, and first the "This week" tab with this week's
-- picks (the same three in every server all week, new ones on Monday at 00:00 UTC, with no countdown). A card shows
-- the item's picture, rarity and name, and a green Buy button with its price (grey while the player is short of coins);
-- what they own says Equip or Equipped. Buying an Epic or Legendary item asks "Sure?" first, and a player who is short
-- of coins is told so at once, without asking the server (as in Bombastic). A tab with something the player can afford
-- has a dot, like the Shop button. The last tab sells coins, the coin boost and the exclusives for Robux (stage 10, see
-- RobuxPage); the "+" on the coin counter opens it.
--
-- The server decides every purchase (see CosmeticsService, Receipts and GamePasses) and puts a bought item on at once;
-- the window only asks and shows the answer. The shop closes when the player's match starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Calendar = require(ReplicatedStorage.Shared.Game.Calendar)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ShopActions = require(script.Parent.Parent.Shop.ShopActions)
local ItemArt = require(script.Parent.ItemArt)
local ItemCard = require(script.Parent.ItemCard)
local MenuWindow = require(script.Parent.MenuWindow)
local RobuxPage = require(script.Parent.RobuxPage)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

-- The window's largest size, the height of the tabs and of the names on them, in pixels. A tab's name sits in a box
-- only as tall as the letters should be, so every name comes out the same size wherever it fits. (A size limit would
-- not do: UITextSizeConstraint counts screen pixels, so the names would not grow and shrink with the rest of the HUD.)
local LARGEST = Vector2.new(780, 560)
local TAB_HEIGHT = 40
local TAB_TEXT = 20
local TAB_GAP = 8
-- Room a tab needs besides its name (the button's padding and a little air), in pixels. Each tab is as wide as its
-- name needs, in proportion, so long names do not come out smaller than short ones.
local TAB_ROOM = 28
local GAP = 10
local CARD_GAP = 10

local ShopWindow = {}

-- The names of the "This week" tab and of the Robux tab; the other tabs are named after their category.
ShopWindow.PICKS = "Picks"
ShopWindow.ROBUX = "Robux"

export type Props = {
	profile: () -> PlayerProfile.View?,
	visible: () -> boolean,
	-- The tab that shows: PICKS, ROBUX or a category. The Locker can open the shop on a category's tab.
	tab: Vide.Source<string>,
	-- The size of the screen in the HUD's units (see UiScale.window).
	area: () -> Vector2,
	onClose: () -> (),
}

-- The category a tab shows, or nil for the "This week" tab.
local function categoryOf(tab: string): Catalogue.Category?
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		if category == tab then
			return category
		end
	end
	return nil
end

function ShopWindow.new(props: Props): Instance
	local message, say = MenuWindow.messages()
	-- The expensive item the "Sure?" question asks about, while it shows.
	local asking = source(nil :: Catalogue.Item?)
	local busy = false

	-- "This week", then a tab for each category with something for sale (titles never are), and the Robux tab.
	local tabs: { string } = { ShopWindow.PICKS }
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		if #Catalogue.forSale(category) > 0 then
			table.insert(tabs, category)
		end
	end
	table.insert(tabs, ShopWindow.ROBUX)

	local function coins(): number
		local view = props.profile()
		return if view ~= nil then view.coins else 0
	end

	local function buy(item: Catalogue.Item)
		local view = props.profile()
		local price = Catalogue.price(item)
		if view == nil or price == nil or busy then
			return
		end
		if view.coins < price then
			say(ShopText.afterBuy("TooPoor"))
			return
		end
		if Cosmetics.needsConfirm(price) and asking() ~= item then
			asking(item)
			return
		end
		asking(nil)
		busy = true
		task.spawn(function()
			local answer = ShopActions.buy(item.id)
			busy = false
			say(ShopText.afterBuy(answer))
		end)
	end

	local function equip(item: Catalogue.Item)
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local answer = ShopActions.equip(item.category, item.id)
			busy = false
			local words = ShopText.afterEquip(answer)
			if words ~= "" then
				say(words)
			end
		end)
	end

	local function card(id: string, index: () -> number): Instance
		local item = Catalogue.item(id) :: Catalogue.Item
		local price = Catalogue.price(item) or 0
		-- "Buy", "Equip" or "Equipped".
		local state = derive(function(): string
			local view = props.profile()
			if view == nil or not Cosmetics.owns(view.locker, id) then
				return "Buy"
			end
			return if view.locker.equipped[item.category] == id then "Equipped" else "Equip"
		end)
		return ItemCard.new({
			item = item,
			layoutOrder = index,
			footer = Style.button({
				Name = "Action",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = function(): Color3
					local now = state()
					if now == "Buy" then
						return if coins() >= price then Style.GREEN else Style.GREY
					end
					return if now == "Equip" then Style.BLUE else Style.GOLD
				end,
				Text = function(): string
					local now = state()
					return if now == "Buy" then "" else now
				end,
				Activated = function()
					local now = state()
					if now == "Buy" then
						buy(item)
					elseif now == "Equip" then
						equip(item)
					end
				end,
				-- The price, while it can be bought.
				create("Frame")({
					Name = "Price",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Visible = function(): boolean
						return state() == "Buy"
					end,
					Style.coin(20, {
						Name = "Coin",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromScale(0, 0.5),
					}),
					Style.text({
						Name = "Amount",
						Position = UDim2.fromOffset(24, 0),
						Size = UDim2.new(1, -24, 1, 0),
						StrokeThickness = 1.5,
						Text = HudText.number(price),
					}),
				}),
			}),
		})
	end

	-- The cards of the open tab: this week's picks (worked out again each time the shop opens), or what is for sale in
	-- the tab's category.
	local cards = derive(function(): { string }
		local tab = props.tab()
		local category: Catalogue.Category? = categoryOf(tab)
		local list: { string } = {}
		if tab == ShopWindow.ROBUX then
			return list
		elseif category == nil then
			props.visible()
			local week = Calendar.weekOf(Workspace:GetServerTimeNow())
			for _, item in Cosmetics.featured(week, Config.shop.featuredCount) do
				table.insert(list, item.id)
			end
		else
			for _, item in Catalogue.forSale(category) do
				table.insert(list, item.id)
			end
		end
		return list
	end)

	-- Each tab's name, and its share of the row: as much as its name needs.
	local names: { string } = {}
	local shares: { number } = {}
	local allShares = 0
	for index, tab in tabs do
		local category: Catalogue.Category? = categoryOf(tab)
		local name = if category ~= nil
			then ShopText.categoryName(category)
			elseif tab == ShopWindow.ROBUX then "Robux"
			else "This week"
		names[index] = name
		local width = TextService:GetTextSize(name, TAB_TEXT, Enum.Font.FredokaOne, Vector2.new(1000, 100)).X
		shares[index] = width + TAB_ROOM
		allShares += shares[index]
	end

	local tabButtons: { Instance } = {}
	for order, tab in tabs do
		local category: Catalogue.Category? = categoryOf(tab)
		local share = shares[order] / allShares
		table.insert(
			tabButtons,
			Style.button({
				Name = tab,
				LayoutOrder = order,
				Size = UDim2.new(share, -TAB_GAP * (#tabs - 1) * share, 1, 0),
				BackgroundColor3 = function(): Color3
					if props.tab() ~= tab then
						return Style.GREY
					elseif tab == ShopWindow.ROBUX then
						return Style.GREEN
					end
					return if category == nil then Style.GOLD else Style.ORANGE
				end,
				Text = "",
				Activated = function()
					props.tab(tab)
				end,
				Style.text({
					Name = "Label",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, 0, 0, TAB_TEXT),
					Text = names[order],
				}),
				Style.dot({
					Visible = function(): boolean
						local view = props.profile()
						return category ~= nil and view ~= nil and Cosmetics.canAffordSomething(view, category)
					end,
				}),
			})
		)
	end

	-- The "Sure?" question, over the whole window.
	local question = create("TextButton")({
		Name = "Question",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Style.OUTLINE,
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 10,
		Visible = function(): boolean
			return asking() ~= nil
		end,
		-- Pressing next to the question cancels it.
		Activated = function()
			asking(nil)
		end,
		Style.corner(18),
		Style.panel({
			Name = "Box",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(420, 200),
			Radius = 16,
			EdgeThickness = 4,
			-- An invisible button under the box's own buttons takes a press on the box, which would otherwise go through
			-- to the cancelling button behind (in Roblox only a button stops a press), so only a press next to it cancels.
			create("TextButton")({
				Name = "Catcher",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
				ZIndex = 0,
			}),
			create("Frame")({
				Name = "Picture",
				Position = UDim2.fromOffset(18, 22),
				Size = UDim2.fromOffset(84, 84),
				BackgroundTransparency = 1,
				ItemArt.live(function(): string
					local item = asking()
					return if item ~= nil then item.id else ""
				end, 84),
			}),
			Style.text({
				Name = "Words",
				Position = UDim2.fromOffset(116, 20),
				Size = UDim2.new(1, -134, 0, 90),
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = function(): string
					local item = asking()
					local price = if item ~= nil then Catalogue.price(item) else nil
					return if item ~= nil and price ~= nil then ShopText.buyQuestion(item, price) else ""
				end,
			}),
			Style.button({
				Name = "Yes",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(0.5, -8, 1, -18),
				Size = UDim2.fromOffset(150, 46),
				BackgroundColor3 = Style.GREEN,
				Text = "Buy",
				Activated = function()
					local item = asking()
					if item ~= nil then
						buy(item)
					end
				end,
			}),
			Style.button({
				Name = "No",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0.5, 8, 1, -18),
				Size = UDim2.fromOffset(150, 46),
				BackgroundColor3 = Style.RED,
				Text = "Cancel",
				Activated = function()
					asking(nil)
				end,
			}),
		}),
	})
	-- A question left open is forgotten when the shop closes.
	Vide.effect(function()
		if not props.visible() then
			asking(nil)
		end
	end)

	return MenuWindow.new({
		name = "ShopWindow",
		title = "Shop",
		visible = props.visible,
		area = props.area,
		largest = LARGEST,
		onClose = props.onClose,
		message = message,
		extras = {
			-- The player's coins, in the title's row, with a "+" that opens the Robux tab.
			Style.panel({
				Name = "Coins",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -72, 0, 12),
				Size = UDim2.fromOffset(184, 38),
				Radius = 19,
				Style.coin(26, {
					Name = "Coin",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 7, 0.5, 0),
				}),
				Style.text({
					Name = "Amount",
					Position = UDim2.fromOffset(40, 5),
					Size = UDim2.new(1, -82, 1, -10),
					TextXAlignment = Enum.TextXAlignment.Left,
					Comic = true,
					Text = function(): string
						return HudText.number(coins())
					end,
				}),
				Style.plus(30, {
					Name = "GetCoins",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -4, 0.5, 0),
					Activated = function()
						props.tab(ShopWindow.ROBUX)
					end,
				}),
			}),
			question,
		},
		body = {
			create("Frame")({
				Name = "Tabs",
				Size = UDim2.new(1, 0, 0, TAB_HEIGHT),
				BackgroundTransparency = 1,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, TAB_GAP),
				}),
				tabButtons,
			}),
			create("ScrollingFrame")({
				Name = "Items",
				Position = UDim2.fromOffset(0, TAB_HEIGHT + GAP),
				Size = UDim2.new(1, 0, 1, -TAB_HEIGHT - GAP),
				Visible = function(): boolean
					return props.tab() ~= ShopWindow.ROBUX
				end,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 6,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				create("UIPadding")({
					PaddingTop = UDim.new(0, 14),
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 14),
					PaddingBottom = UDim.new(0, 8),
				}),
				create("UIGridLayout")({
					CellSize = UDim2.fromOffset(ItemCard.SIZE.X, ItemCard.SIZE.Y),
					CellPadding = UDim2.fromOffset(CARD_GAP, 12),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Vide.values(cards, card),
			}),
			RobuxPage({
				profile = props.profile,
				visible = function(): boolean
					return props.visible() and props.tab() == ShopWindow.ROBUX
				end,
				top = TAB_HEIGHT + GAP,
				say = say,
				equip = equip,
			}),
		},
	})
end

return ShopWindow
