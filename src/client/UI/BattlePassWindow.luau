--!strict

-- The Battle Pass window (stage 9): the season's 30 tiers side by side, each with the free track's reward on top and the
-- premium track's under it, and at the top the season, the player's tier and the XP the next tier takes. A reward is
-- given the moment its tier is reached, so there is nothing to claim: a given reward shows bright with a tick, one still
-- to come is dimmed, and the premium track shows a padlock until the player owns the season's premium pass. Pressing a
-- reward says what it is and what it takes. The window opens on the player's tier, and opening it clears the Battle Pass
-- button's dot. Between seasons (or before the first) it says when the next one comes. The Get Premium button shows
-- the season's premium pass's price and opens Roblox's purchase prompt (stage 10), or says it is coming soon while the
-- season has no developer product yet.
--
-- The server gives every reward and pays for the premium pass (see BattlePass, PlayerData and Receipts); the window
-- only shows the player's data.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ProgressText = require(ReplicatedStorage.Shared.Game.ProgressText)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ProgressActions = require(script.Parent.Parent.Progress.ProgressActions)
local Prices = require(script.Parent.Parent.Shop.Prices)
local ShopActions = require(script.Parent.Parent.Shop.ShopActions)
local Clock = require(script.Parent.Clock)
local ItemCard = require(script.Parent.ItemCard)
local MenuWindow = require(script.Parent.MenuWindow)
local Style = require(script.Parent.Style)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

-- The window's largest size; the height of the row at the top (the season, the tier and the XP bar); the width of the
-- track names on the left; the height of the tier numbers; the gap between things; the room for the scroll bar; and the
-- smallest and largest size of a reward's box (it grows with the window's height), in pixels.
local LARGEST = Vector2.new(780, 560)
local TOP_HEIGHT = 64
local NAMES_WIDTH = 92
local NUMBER_HEIGHT = 24
local GAP = 8
local SCROLL_BAR = 10
local SMALLEST_CELL = 64
local LARGEST_CELL = 148
-- How big a reward's picture is drawn, about (for the thickness of its lines).
local PICTURE_PIXELS = 60
-- How long the row of tiers takes to slide to the player's tier when the window opens, in seconds.
local SLIDE_SECONDS = 0.35

export type Props = {
	profile: () -> PlayerProfile.View?,
	visible: () -> boolean,
	-- The size of the screen in the HUD's units (see UiScale.window).
	area: () -> Vector2,
	onClose: () -> (),
}

type Reward = {
	item: string?,
	coins: number,
}

-- Only build 3D previews while the pass is open, including after a season changes.
local function rewardPicture(id: () -> string?, visible: () -> boolean): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	Vide.effect(function()
		if not visible() then
			return
		end
		local key = id()
		if not key then
			return
		end
		local art = ItemCard.picture(Catalogue.item(key), PICTURE_PIXELS)
		art.Parent = holder
		Vide.cleanup(function()
			art:Destroy()
		end)
	end)
	return holder
end

local function BattlePassWindow(props: Props): Instance
	local message, say = MenuWindow.messages()
	local clock = Clock.ticking(props.visible)
	local season = derive(function(): number
		return Seasons.numberAt(clock())
	end)
	local rewards = derive(function(): Seasons.Season?
		return Seasons.get(season())
	end)
	-- The player's pass in this season (a fresh one if the season changed since their data was last brought up to date).
	local pass = derive(function(): BattlePass.PassData
		local view = props.profile()
		local number = season()
		return if view ~= nil then BattlePass.current(view.pass, number) else BattlePass.new(number)
	end)
	-- The season's premium pass for Robux. Roblox is asked for its price once the window has been opened.
	local opened = source(false)
	Vide.effect(function()
		if props.visible() then
			opened(true)
		end
	end)
	local premiumProduct = derive(function(): number
		return Offers.premiumProduct(season())
	end)
	local function premiumPrice(): Offers.Price
		return if opened() then Prices.of("Product", premiumProduct()) else "Asking"
	end
	local tier = derive(function(): number
		return BattlePass.tierOf(pass().xp)
	end)

	-- How big a reward's box is: as big as the window's height allows, between the smallest and the largest size.
	local cell = derive(function(): number
		local size = UiScale.window(props.area(), LARGEST)
		local track = size.Y - MenuWindow.HEADER - MenuWindow.FOOTER - TOP_HEIGHT - GAP
		local fits = math.floor((track - NUMBER_HEIGHT - 2 * GAP - SCROLL_BAR) / 2)
		return math.clamp(fits, SMALLEST_CELL, LARGEST_CELL)
	end)

	-- Opening the window clears the button's dot: the server remembers the tier the player has seen.
	local askedTier = -1
	Vide.effect(function()
		if not props.visible() then
			askedTier = -1
			return
		end
		local mine = pass()
		local now = BattlePass.tierOf(mine.xp)
		if BattlePass.hasNew(mine) and now ~= askedTier then
			askedTier = now
			ProgressActions.passSeen()
		end
	end)

	local function rewardCell(track: Seasons.Track, number: number): Instance
		local reward = derive(function(): Reward
			local current = rewards()
			if current == nil then
				return { item = nil, coins = 0 }
			end
			local item, coins = BattlePass.reward(current, track, number)
			return { item = item, coins = coins }
		end)
		local function item(): Catalogue.Item?
			local id = reward().item
			return if id ~= nil then Catalogue.item(id) else nil
		end
		local function rarity(): Color3
			local shown = item()
			return if shown ~= nil then Catalogue.rarityColor(shown.rarity) else Style.GOLD
		end
		local given = derive(function(): boolean
			local mine = pass()
			return number <= (if track == "Free" then mine.freeGiven else mine.premiumGiven)
		end)
		local function isCoins(): boolean
			return reward().item == nil
		end
		return create("TextButton")({
			Name = track,
			LayoutOrder = if track == "Free" then 2 else 3,
			Size = function(): UDim2
				return UDim2.fromOffset(cell(), cell())
			end,
			BackgroundColor3 = function(): Color3
				return if track == "Premium" then Color3.fromRGB(255, 235, 174) else ShopStyle.CARD
			end,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Activated = function()
				local shown = reward()
				local mine = pass()
				local xpToGo = math.max(0, number * Config.pass.tierXp - mine.xp)
				say(ProgressText.reward(track, number, shown.item, shown.coins, given(), mine.premium, xpToGo))
			end,
			Style.corner(12),
			create("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = function(): Color3
					return if given()
						then ShopStyle.GREEN
						elseif track == "Premium" then ShopStyle.GOLD
						else ShopStyle.EDGE
				end,
				Thickness = function(): number
					return if given() then 3 else 2
				end,
			}),
			ShopStyle.shadow(4),
			create("Frame")({
				Name = "Glow",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.74, 0.74),
				BackgroundColor3 = rarity,
				BackgroundTransparency = 0.6,
				BorderSizePixel = 0,
				Visible = function(): boolean
					return not isCoins()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			}),
			create("Frame")({
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.64, 0.64),
				BackgroundTransparency = 1,
				Visible = function(): boolean
					return not isCoins()
				end,
				rewardPicture(function(): string?
					return reward().item
				end, props.visible),
			}),
			-- A coin tier: a coin and how many.
			create("Frame")({
				Name = "Coins",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = isCoins,
				ShopStyle.coin(30, {
					Name = "Coin",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.4),
				}),
				ShopStyle.text({
					Name = "Amount",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(0.5, 0.64),
					Size = UDim2.new(1, -12, 0.24, 0),
					Headline = true,

					TextColor3 = ShopStyle.NAVY,
					Text = function(): string
						return `+{HudText.number(reward().coins)}`
					end,
				}),
			}),
			-- Not given yet: dimmed.
			create("Frame")({
				Name = "Dim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Style.OUTLINE,
				BackgroundTransparency = 0.9,
				BorderSizePixel = 0,
				ZIndex = 2,
				Visible = function(): boolean
					return not given()
				end,
				Style.corner(12),
			}),
			-- The premium track without the premium pass: a padlock.
			create("Frame")({
				Name = "Lock",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -4, 1, -4),
				Size = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 3,
				Visible = function(): boolean
					return track == "Premium" and not pass().premium
				end,
				ItemCard.padlock(),
			}),
			Style.tick(24, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 4),
				ZIndex = 3,
				Visible = given,
			}),
		})
	end

	local function column(number: number): Instance
		return create("Frame")({
			Name = `Tier{number}`,
			LayoutOrder = number,
			Size = function(): UDim2
				return UDim2.fromOffset(cell(), NUMBER_HEIGHT + 2 * GAP + 2 * cell())
			end,
			BackgroundTransparency = 1,
			create("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, GAP),
			}),
			-- The tier's number: gold once reached, blue for the next one.
			MenuWindow.card({
				Name = "Number",
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, NUMBER_HEIGHT),
				Radius = 8,
				EdgeThickness = 1,
				EdgeColor = ShopStyle.EDGE,
				BackgroundColor3 = function(): Color3
					local now = tier()
					if number <= now then
						return Style.GOLD
					end
					return if number == now + 1 then ShopStyle.LAGOON else ShopStyle.SOFT
				end,
				Style.text({
					Position = UDim2.fromOffset(4, 2),
					Size = UDim2.new(1, -8, 1, -4),
					Comic = true,
					StrokeThickness = 1.5,
					Text = tostring(number),
				}),
			}),
			rewardCell("Free", number),
			rewardCell("Premium", number),
		})
	end

	local columns: { GuiObject } = {}
	for number = 1, Config.pass.tiers do
		table.insert(columns, column(number) :: GuiObject)
	end

	-- (A controller selects the rewards in it, not the row itself.)
	local scroller = create("ScrollingFrame")({
		Name = "Tiers",
		Position = UDim2.fromOffset(NAMES_WIDTH + GAP, 0),
		Size = UDim2.new(1, -NAMES_WIDTH - GAP, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Selectable = false,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = ShopStyle.LAGOON,
		ScrollingDirection = Enum.ScrollingDirection.X,
		HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, GAP),
		}),
		create("UIPadding")({
			PaddingRight = UDim.new(0, GAP),
		}),
		columns,
	}) :: ScrollingFrame

	-- When the window opens, the row of tiers slides to the player's tier, with the tier before it still in sight. A
	-- scrolling frame counts its position in screen pixels, so the distance is measured on the screen, once the window
	-- has finished popping in (while it pops in, it is drawn smaller).
	Vide.effect(function()
		if not props.visible() then
			return
		end
		local now = Vide.untrack(tier)
		scroller.CanvasPosition = Vector2.zero
		local slide = task.delay(MenuWindow.POP_SECONDS + 0.05, function()
			local first = columns[math.max(1, now - 1)]
			local offset = first.AbsolutePosition.X - columns[1].AbsolutePosition.X
			TweenService:Create(
				scroller,
				TweenInfo.new(SLIDE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ CanvasPosition = Vector2.new(offset, 0) }
			):Play()
		end)
		Vide.cleanup(function()
			task.cancel(slide)
		end)
	end)

	local function trackName(name: string, color: Color3, order: number): Instance
		return MenuWindow.card({
			Name = name,
			LayoutOrder = order,
			Size = function(): UDim2
				return UDim2.new(1, 0, 0, cell())
			end,
			BackgroundColor3 = color,
			EdgeColor = color,
			Style.buttonShade(),
			Radius = 12,
			Style.text({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -10, 0, 22),
				Comic = true,
				StrokeThickness = 2,
				Text = name,
			}),
		})
	end

	local hasPass = derive(function(): boolean
		return rewards() ~= nil
	end)

	return MenuWindow.new({
		name = "BattlePassWindow",
		title = "Battle Pass",
		visible = props.visible,
		area = props.area,
		largest = LARGEST,
		onClose = props.onClose,
		message = message,
		extras = {
			-- The premium pass, in the title's row: a button to get it (with its price), or that the player has it.
			Style.button({
				Name = "GetPremium",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -72, 0, 8),
				Size = UDim2.fromOffset(240, 38),
				BackgroundColor3 = Style.GOLD,
				Text = function(): string
					return ShopText.premiumButton(premiumPrice())
				end,
				Visible = function(): boolean
					return hasPass() and not pass().premium
				end,
				Activated = function()
					if premiumPrice() == "Soon" or not ShopActions.buyWithRobux("Product", premiumProduct()) then
						say("The premium pass is coming soon")
					end
				end,
			}),
			MenuWindow.card({
				Name = "PremiumOwned",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -72, 0, 8),
				Size = UDim2.fromOffset(190, 38),
				BackgroundColor3 = Style.GOLD,
				Radius = 12,
				Visible = function(): boolean
					return hasPass() and pass().premium
				end,
				Style.text({
					Position = UDim2.fromOffset(8, 5),
					Size = UDim2.new(1, -16, 1, -10),
					StrokeThickness = 1.5,
					Text = "Premium owned",
				}),
			}),
		},
		body = {
			-- At the top: the season and when it ends, the player's tier, and the XP to the next one.
			create("Frame")({
				Name = "Top",
				Size = UDim2.new(1, 0, 0, TOP_HEIGHT),
				BackgroundTransparency = 1,
				Visible = hasPass,
				create("Frame")({
					Name = "Season",
					Size = UDim2.new(0, 300, 1, 0),
					BackgroundTransparency = 1,
					ShopStyle.text({
						Name = "SeasonName",
						Position = UDim2.fromOffset(0, 2),
						Size = UDim2.new(1, 0, 0, 30),
						TextXAlignment = Enum.TextXAlignment.Left,
						Headline = true,

						TextColor3 = ShopStyle.NAVY,
						Text = function(): string
							local current = rewards()
							return if current ~= nil then `Season {season()}: {current.name}` else ""
						end,
					}),
					ShopStyle.text({
						Name = "Ends",
						Position = UDim2.fromOffset(0, 38),
						Size = UDim2.new(1, 0, 0, 22),
						TextXAlignment = Enum.TextXAlignment.Left,

						TextColor3 = ShopStyle.SOFT,
						Text = function(): string
							return ProgressText.seasonEnds(Seasons.endsAt(season()) - clock())
						end,
					}),
				}),
				MenuWindow.card({
					Name = "Tier",
					EdgeColor = ShopStyle.BRASS,
					Style.buttonShade(),
					Position = UDim2.fromOffset(312, 0),
					Size = UDim2.fromOffset(TOP_HEIGHT, TOP_HEIGHT),
					BackgroundColor3 = Style.GOLD,
					Radius = 18,
					Style.text({
						Name = "Label",
						Position = UDim2.fromOffset(4, 6),
						Size = UDim2.new(1, -8, 0, 16),
						StrokeThickness = 1.5,
						Text = "TIER",
					}),
					Style.text({
						Name = "Number",
						Position = UDim2.fromOffset(4, 22),
						Size = UDim2.new(1, -8, 0, 34),
						Comic = true,
						StrokeThickness = 2.5,
						Text = function(): string
							return tostring(tier())
						end,
					}),
				}),
				create("Frame")({
					Name = "Xp",
					Position = UDim2.fromOffset(312 + TOP_HEIGHT + 16, 0),
					Size = UDim2.new(1, -(312 + TOP_HEIGHT + 16), 1, 0),
					BackgroundTransparency = 1,
					ShopStyle.text({
						Name = "Words",
						Position = UDim2.fromOffset(0, 6),
						Size = UDim2.new(1, 0, 0, 22),
						TextXAlignment = Enum.TextXAlignment.Left,

						Text = function(): string
							local into, needed = BattlePass.intoTier(pass().xp)
							return ProgressText.tierXp(into, needed, tier(), Config.pass.tiers)
						end,
					}),
					create("Frame")({
						Name = "Bar",
						Position = UDim2.fromOffset(0, 34),
						Size = UDim2.new(1, 0, 0, 22),
						BackgroundColor3 = ShopStyle.MINT,
						BorderSizePixel = 0,
						create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
						create("UIStroke")({ Color = ShopStyle.LAGOON, Thickness = 2 }),
						create("Frame")({
							Name = "Fill",
							Size = function(): UDim2
								local into, needed = BattlePass.intoTier(pass().xp)
								return UDim2.fromScale(if needed > 0 then into / needed else 0, 1)
							end,
							BackgroundColor3 = ShopStyle.TURQUOISE,
							Style.buttonShade(),
							BorderSizePixel = 0,
							create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
						}),
					}),
				}),
			}),
			-- The tiers: the track names on the left, and the tiers in a row that scrolls sideways.
			create("Frame")({
				Name = "Tracks",
				Position = UDim2.fromOffset(0, TOP_HEIGHT + GAP),
				Size = UDim2.new(1, 0, 1, -TOP_HEIGHT - GAP),
				BackgroundTransparency = 1,
				Visible = hasPass,
				create("Frame")({
					Name = "Names",
					Size = UDim2.new(0, NAMES_WIDTH, 1, 0),
					BackgroundTransparency = 1,
					create("UIListLayout")({
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, GAP),
					}),
					create("Frame")({
						Name = "Space",
						LayoutOrder = 1,
						Size = UDim2.new(1, 0, 0, NUMBER_HEIGHT),
						BackgroundTransparency = 1,
					}),
					trackName("Free", ShopStyle.TURQUOISE, 2),
					trackName("Premium", ShopStyle.CORAL, 3),
				}),
				scroller,
			}),
			-- Between seasons, or before the first: when the next one comes.
			create("Frame")({
				Name = "NoSeason",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = function(): boolean
					return not hasPass()
				end,
				ShopStyle.text({
					Name = "Headline",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 0.5, -6),
					Size = UDim2.new(1, -40, 0, 40),
					Headline = true,

					TextColor3 = ShopStyle.NAVY,
					Text = function(): string
						if season() == 0 then
							return `The Battle Pass starts in {HudText.timeLeft(Seasons.startsAt(1) - clock())}`
						end
						return "A new season is coming soon!"
					end,
				}),
				ShopStyle.text({
					Name = "Line",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0.5, 6),
					Size = UDim2.new(1, -40, 0, 26),

					Text = "Matches still pay coins and XP, and the quests go on",
				}),
			}),
		},
	})
end

return BattlePassWindow
