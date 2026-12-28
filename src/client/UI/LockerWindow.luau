--!strict

-- The Locker (stage 8): what the player wears, one slot per category (glove, spring, hit effect, splash, comic text
-- and title). On the left a live preview of their glove punching with their hit effect and comic word, and their
-- profile with their stats; on the right the six slots, and every item for the chosen slot: what they own first (press
-- it to equip it), then what they do not own yet, dimmed with a padlock and how to get it (press it to try it on in the
-- preview; an item sold in the shop, for coins or Robux, has a Shop button that opens the shop on its tab). The comic
-- text and title slots can be emptied with "None". Items they have not looked at yet say NEW until they open their
-- slot.
--
-- The server decides every change (see CosmeticsService). A change shows at once in the lobby, and nothing can change
-- during a match: the Locker closes when the player's match starts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ShopActions = require(script.Parent.Parent.Shop.ShopActions)
local ItemPicture = require(script.Parent.Shop.ItemPicture)
local GlovePreview = require(script.Parent.GlovePreview)
local ItemArt = require(script.Parent.ItemArt)
local ItemCard = require(script.Parent.ItemCard)
local MenuWindow = require(script.Parent.MenuWindow)
local Style = require(script.Parent.Style)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

-- The window's largest size, the left column's width and the preview's height, in pixels.
local LARGEST = Vector2.new(780, 560)
local LEFT_WIDTH = 250
local PREVIEW_HEIGHT = 160
local GAP = 12
-- The slot buttons: three in a row, this tall, with a picture of what is worn and the slot's name. The name's box is
-- only as tall as the letters should be, so every name comes out the same size wherever it fits. (A size limit would
-- not do: UITextSizeConstraint counts screen pixels, so the names would not grow and shrink with the rest of the HUD.)
local SLOT_HEIGHT = 46
local SLOT_PICTURE = 34
local SLOT_TEXT = 20
-- The "None" card of a slot that can be empty has this in front of the slot's name as its key.
local NONE = "none:"

export type Props = {
	profile: () -> PlayerProfile.View?,
	visible: () -> boolean,
	-- The size of the screen in the HUD's units (see UiScale.window).
	area: () -> Vector2,
	onClose: () -> (),
	-- Opens the shop on the tab that sells this item.
	openShop: (item: Catalogue.Item) -> (),
}

-- The slot of a "None" card, from its key.
local function emptySlot(key: string): Catalogue.Category
	for _, category: Catalogue.Category in Catalogue.CATEGORIES do
		if key == NONE .. category then
			return category
		end
	end
	error(`LockerWindow: {key} is not a card`)
end

-- How the player gets an item they do not own yet (a Battle Pass item says its tier in this season's pass).
local function howToGet(item: Catalogue.Item, view: PlayerProfile.View): string
	local season = Seasons.numberAt(workspace:GetServerTimeNow())
	return ShopText.howToGet(item, PlayerProfile.milestones(view), season)
end

-- One number in the profile: what it is on the left, the number on the right.
local function stat(order: number, label: string, value: () -> number): Instance
	return create("Frame")({
		Name = label,
		Style.corner(6),
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = if order % 2 == 1 then 0.45 else 1,
		BackgroundColor3 = ShopStyle.MINT,
		ShopStyle.text({
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.fromScale(0.7, 1),
			TextXAlignment = Enum.TextXAlignment.Left,

			TextColor3 = ShopStyle.SOFT,
			Text = label,
		}),
		ShopStyle.text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 0),
			Size = UDim2.fromScale(0.3, 1),
			TextXAlignment = Enum.TextXAlignment.Right,

			Text = function(): string
				return HudText.number(value())
			end,
		}),
	})
end

local function LockerWindow(props: Props): Instance
	local message, say = MenuWindow.messages()
	-- The slot whose items show, and the item tried on in the preview ("" for none).
	-- (Made through `any`: Luau would otherwise widen the category to any string.)
	local slot: Vide.Source<Catalogue.Category> = source("Glove" :: any)
	local trying = source("")
	-- The items that were new when their slot was opened: they keep saying NEW while it stays open.
	local justSeen = source({} :: { [string]: boolean })
	local busy = false

	local function locker(): Cosmetics.Locker
		local view = props.profile()
		return if view ~= nil then view.locker else Cosmetics.newLocker()
	end
	-- What the player wears in a slot ("" for an empty one).
	local function wearing(category: Catalogue.Category): () -> string
		return function(): string
			return locker().equipped[category] or Catalogue.default(category)
		end
	end
	-- What the preview and the profile show for a slot: the item tried on if it is of that kind, else what is worn.
	local function showing(category: Catalogue.Category): () -> string
		local worn = wearing(category)
		return function(): string
			local item = Catalogue.item(trying())
			return if item ~= nil and item.category == category then item.id else worn()
		end
	end

	local selectedSplash = showing("Splash")
	local function choose(category: Catalogue.Category)
		slot(category)
		trying("")
		local fresh: { [string]: boolean } = {}
		for id in Vide.untrack(locker).unseen do
			local item = Catalogue.item(id)
			if item ~= nil and item.category == category then
				fresh[id] = true
			end
		end
		justSeen(fresh)
		if next(fresh) ~= nil then
			ShopActions.markSeen(category)
		end
	end

	-- Opening the Locker shows the first slot with something new in it, or the slot it showed last.
	Vide.effect(function()
		if not props.visible() then
			return
		end
		Vide.untrack(function()
			local mine = locker()
			local first: Catalogue.Category? = nil
			for _, category: Catalogue.Category in Catalogue.CATEGORIES do
				if Cosmetics.isNew(mine, category) then
					first = category
					break
				end
			end
			choose(first or slot())
		end)
	end)

	local function equip(category: Catalogue.Category, id: string)
		if busy then
			return
		end
		busy = true
		trying("")
		task.spawn(function()
			local answer = ShopActions.equip(category, id)
			busy = false
			local words = ShopText.afterEquip(answer)
			if words ~= "" then
				say(words)
			end
		end)
	end

	local function slotButton(category: Catalogue.Category, order: number): Instance
		return Style.button({
			Name = category,
			LayoutOrder = order,
			BackgroundColor3 = function(): Color3
				return if slot() == category then ShopStyle.CORAL else ShopStyle.MINT
			end,
			Text = "",
			Activated = function()
				choose(category)
			end,
			create("Frame")({
				Name = "Worn",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(SLOT_PICTURE, SLOT_PICTURE),
				BackgroundTransparency = 1,
				ItemArt.live(wearing(category), SLOT_PICTURE),
			}),
			ShopStyle.text({
				Name = "Label",
				TextColor3 = function(): Color3
					return if slot() == category then Style.WHITE else ShopStyle.NAVY
				end,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, SLOT_PICTURE + 6, 0.5, 0),
				Size = UDim2.new(1, -SLOT_PICTURE - 6, 0, SLOT_TEXT),
				TextXAlignment = Enum.TextXAlignment.Left,

				Text = ShopText.slotName(category),
			}),
			Style.dot({
				Visible = function(): boolean
					return Cosmetics.isNew(locker(), category)
				end,
			}),
		})
	end

	-- The ids of the cards for the chosen slot, in order ("None" first where the slot can be empty).
	local cards = derive(function(): { string }
		local category: Catalogue.Category = slot()
		local list: { string } = {}
		if Catalogue.canBeEmpty(category) then
			table.insert(list, NONE .. category)
		end
		for _, item in Cosmetics.lockerOrder(locker(), category) do
			table.insert(list, item.id)
		end
		return list
	end)

	local function card(key: string, index: () -> number): Instance
		local item = Catalogue.item(key)
		local category: Catalogue.Category = if item ~= nil then item.category else emptySlot(key)
		local id = if item ~= nil then item.id else ""
		local owned = derive(function(): boolean
			return item == nil or Cosmetics.owns(locker(), id)
		end)
		local worn = derive(function(): boolean
			return wearing(category)() == id
		end)
		local function footerVisible(kind: string): () -> boolean
			return function(): boolean
				if worn() then
					return kind == "Worn"
				elseif owned() then
					return kind == "Equip"
				end
				local sold = item ~= nil and (item.source == "Shop" or item.source == "Robux")
				return kind == (if sold then "Shop" else "Hint")
			end
		end
		return ItemCard.new({
			item = item,
			layoutOrder = index,
			isNew = function(): boolean
				return justSeen()[id] == true or locker().unseen[id] == true
			end,
			locked = function(): boolean
				return not owned()
			end,
			chosen = function(): boolean
				return id ~= "" and trying() == id
			end,
			onPress = function()
				if owned() then
					if not worn() then
						equip(category, id)
					end
				elseif item ~= nil then
					trying(id)
					local view = props.profile()
					if view ~= nil then
						say(`{item.name}: {howToGet(item, view)}`)
					end
				end
			end,
			footer = create("Frame")({
				Name = "Actions",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				MenuWindow.card({
					Name = "Worn",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = ShopStyle.WORN,
					EdgeColor = ShopStyle.WORN_INK,
					Radius = 12,
					Visible = footerVisible("Worn"),
					ShopStyle.text({
						Position = UDim2.fromOffset(6, 5),
						Size = UDim2.new(1, -12, 1, -10),

						Text = "Equipped",
						TextColor3 = ShopStyle.WORN_INK,
					}),
				}),
				Style.button({
					Name = "Equip",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Style.BLUE,
					Text = "Equip",
					Visible = footerVisible("Equip"),
					Activated = function()
						equip(category, id)
					end,
				}),
				Style.button({
					Name = "Shop",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Style.GREEN,
					Text = "Shop",
					Visible = footerVisible("Shop"),
					Activated = function()
						if item ~= nil then
							props.openShop(item)
						end
					end,
				}),
				ShopStyle.text({
					Name = "Hint",
					Size = UDim2.fromScale(1, 1),

					TextWrapped = true,
					Visible = footerVisible("Hint"),
					Text = function(): string
						local view = props.profile()
						return if item ~= nil and view ~= nil then howToGet(item, view) else ""
					end,
				}),
			}),
		})
	end

	local function count(read: (view: PlayerProfile.View) -> number): () -> number
		return function(): number
			local view = props.profile()
			return if view ~= nil then read(view) else 0
		end
	end
	local titleShown = showing("Title")

	local slotButtons: { Instance } = {}
	for order, category: Catalogue.Category in Catalogue.CATEGORIES do
		table.insert(slotButtons, slotButton(category, order))
	end

	local scenes: { [string]: () -> Instance } = {}
	scenes.Glove = function(): Instance
		return GlovePreview({
			glove = showing("Glove"),
			spring = showing("Spring"),
			hit = showing("HitEffect"),
			comic = showing("ComicText"),
			running = props.visible,
			size = Vector2.new(LEFT_WIDTH, PREVIEW_HEIGHT),
		})
	end
	for _, item in Catalogue.inCategory("Splash") do
		scenes[item.id] = function(): Instance
			return ItemPicture.moving(item, function(category: Catalogue.Category): string
				return showing(category)()
			end, props.visible, { Size = UDim2.fromOffset(LEFT_WIDTH, PREVIEW_HEIGHT) })
		end
	end
	local preview = Vide.switch(function(): string
		if not props.visible() then
			return ""
		end
		return if slot() == "Splash" then selectedSplash() else "Glove"
	end)(scenes :: any) :: any
	return MenuWindow.new({
		name = "LockerWindow",
		title = "Locker",
		visible = props.visible,
		area = props.area,
		largest = LARGEST,
		onClose = props.onClose,
		message = message,
		body = {
			-- On the left: the preview, and the profile under it.
			create("Frame")({
				Name = "Left",
				Size = UDim2.new(0, LEFT_WIDTH, 1, 0),
				BackgroundTransparency = 1,
				preview,
				MenuWindow.card({
					Name = "Profile",
					Position = UDim2.fromOffset(0, PREVIEW_HEIGHT + GAP),
					Size = UDim2.new(1, 0, 1, -PREVIEW_HEIGHT - GAP),
					BackgroundColor3 = ShopStyle.CARD,
					Radius = 14,
					-- (It scrolls on a screen too short to show it all.)
					create("ScrollingFrame")({
						Name = "Lines",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ScrollBarThickness = 4,
						ScrollingDirection = Enum.ScrollingDirection.Y,
						AutomaticCanvasSize = Enum.AutomaticSize.Y,
						CanvasSize = UDim2.new(),
						create("UIPadding")({
							PaddingTop = UDim.new(0, 8),
							PaddingBottom = UDim.new(0, 8),
							PaddingLeft = UDim.new(0, 12),
							PaddingRight = UDim.new(0, 12),
						}),
						create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
						ShopStyle.text({
							Name = "PlayerName",
							LayoutOrder = 1,
							Size = UDim2.new(1, 0, 0, 28),
							TextXAlignment = Enum.TextXAlignment.Left,
							Headline = true,
							Text = Players.LocalPlayer.DisplayName,
						}),
						ShopStyle.text({
							Name = "Title",
							LayoutOrder = 2,
							Size = UDim2.new(1, 0, 0, 22),
							TextXAlignment = Enum.TextXAlignment.Left,

							TextColor3 = function(): Color3
								local item = Catalogue.item(titleShown())
								return if item ~= nil
									then Catalogue.rarityColor(item.rarity):Lerp(ShopStyle.NAVY, 0.55)
									else ShopStyle.SOFT
							end,
							Text = function(): string
								local look = Catalogue.titleLook(titleShown())
								return if look ~= nil then look.text else "No title"
							end,
						}),
						stat(
							3,
							"Wins",
							count(function(view: PlayerProfile.View): number
								return view.wins
							end)
						),
						stat(
							4,
							"Knock-offs",
							count(function(view: PlayerProfile.View): number
								return view.knockOffs
							end)
						),
						stat(
							5,
							"Matches played",
							count(function(view: PlayerProfile.View): number
								return view.matchesPlayed
							end)
						),
						stat(
							7,
							"Pop-Up Punch",
							count(function(view: PlayerProfile.View): number
								return view.popUpPunchBest
							end)
						),
						stat(
							8,
							"Glove Survival",
							count(function(view: PlayerProfile.View): number
								return view.gloveSurvivalBest
							end)
						),
						stat(
							10,
							"Legacy Park best",
							count(function(view: PlayerProfile.View): number
								return view.parkBest
							end)
						),
						stat(
							9,
							"Battle Pass tier",
							count(function(view: PlayerProfile.View): number
								local season = Seasons.numberAt(workspace:GetServerTimeNow())
								return BattlePass.tierOf(BattlePass.current(view.pass, season).xp)
							end)
						),
					}),
				}),
			}),
			-- On the right: the slots, and the items for the chosen one.
			create("Frame")({
				Name = "Right",
				Position = UDim2.fromOffset(LEFT_WIDTH + GAP, 0),
				Size = UDim2.new(1, -LEFT_WIDTH - GAP, 1, 0),
				BackgroundTransparency = 1,
				create("Frame")({
					Name = "Slots",
					Size = UDim2.new(1, 0, 0, 2 * SLOT_HEIGHT + 8),
					BackgroundTransparency = 1,
					create("UIGridLayout")({
						CellSize = UDim2.new(1 / 3, -6, 0, SLOT_HEIGHT),
						CellPadding = UDim2.fromOffset(8, 8),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					slotButtons,
				}),
				create("ScrollingFrame")({
					Name = "Items",
					Position = UDim2.fromOffset(0, 2 * SLOT_HEIGHT + 8 + GAP),
					Size = UDim2.new(1, 0, 1, -(2 * SLOT_HEIGHT + 8 + GAP)),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageColor3 = ShopStyle.LAGOON,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					create("UIPadding")({
						PaddingTop = UDim.new(0, 14),
						PaddingLeft = UDim.new(0, 8),
						PaddingRight = UDim.new(0, 12),
						PaddingBottom = UDim.new(0, 8),
					}),
					create("UIGridLayout")({
						CellSize = UDim2.fromOffset(ItemCard.SIZE.X, ItemCard.SIZE.Y),
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						CellPadding = UDim2.fromOffset(10, 12),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Vide.values(cards, card),
				}),
			}),
		},
	})
end

return LockerWindow
