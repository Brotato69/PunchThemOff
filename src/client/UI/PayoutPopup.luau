--!strict

-- The payout pop-up: after a match, once the player is back in the lobby, a small card shows what the match paid them,
-- line by line (taking part, time alive, knock-offs, the place and any bonuses), and the coins and XP in all. It pops in,
-- goes away by itself after Config.hud.payoutSeconds, and a tap closes it sooner. It never lies half behind an open
-- window: it is hidden there, and a payout that comes while one is open waits until it closes. It stands on the right, and
-- on a phone, where the punch button is there, at the bottom (see PayoutLayout). It only shows what the server sent
-- (Net.payout).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Config = require(ReplicatedStorage.Shared.Config)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Net = require(ReplicatedStorage.Shared.Net)
local Payout = require(ReplicatedStorage.Shared.Game.Payout)
local PayoutLayout = require(ReplicatedStorage.Shared.Game.PayoutLayout)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

-- The room beside the lines.
local EDGE = 18
-- The card pops in: it starts this much smaller and grows to its size in this many seconds.
local POP_SCALE = 0.6
local POP_SECONDS = 0.25

local function lineView(line: Payout.Line, index: () -> number): Instance
	return create("Frame")({
		Name = "Line",
		LayoutOrder = index,
		Size = UDim2.new(1, 0, 0, PayoutLayout.LINE),
		BackgroundTransparency = 1,
		Style.text({
			Name = "Label",
			Position = UDim2.fromOffset(0, 2),
			Size = UDim2.new(0.74, 0, 1, -4),
			TextXAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 1.5,
			Text = Payout.label(line),
		}),
		Style.text({
			Name = "Coins",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 2),
			Size = UDim2.new(0.26, 0, 1, -4),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Style.GOLD,
			StrokeThickness = 1.5,
			Text = `+{HudText.number(line.coins)}`,
		}),
	})
end

-- The pop-up, to put on the HUD. `canShow` says when it may show: a payout waits until the player is in the lobby with no
-- match running and no window open. `area` is the size of the screen in the HUD's units, of which the card keeps `above`
-- free at the top and `under` at the bottom.
local function PayoutPopup(
	canShow: () -> boolean,
	profile: () -> PlayerProfile.View?,
	area: () -> Vector2,
	above: () -> number,
	under: () -> number
): Instance
	local shown = source(nil :: Payout.Payout?)
	local lines = derive(function(): { Payout.Line }
		local payout = shown()
		return if payout ~= nil then payout.lines else {}
	end)
	local layout = derive(function(): PayoutLayout.Layout
		return PayoutLayout.of(area(), above(), under(), #lines())
	end)
	-- On a low card the title and the totals take the left part, and the lines stand beside them.
	local low = derive(function(): boolean
		return layout().low
	end)
	-- A payout that arrived while the player was still in the match (the winner's name shows first), or had a window open.
	local pending: Payout.Payout? = nil
	local shownCount = 0
	local pop = create("UIScale")({ Scale = 1 }) :: UIScale

	local function show(payout: Payout.Payout)
		shownCount += 1
		local mine = shownCount
		shown(payout)
		pop.Scale = POP_SCALE
		TweenService
			:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
		task.delay(Config.hud.payoutSeconds, function()
			if shownCount == mine then
				shown(nil)
			end
		end)
	end

	Vide.cleanup(Net.payout:connect(function(payout: Payout.Payout)
		if canShow() then
			show(payout)
		else
			pending = payout
		end
	end))
	Vide.effect(function()
		local payout = pending
		if canShow() and payout ~= nil then
			pending = nil
			show(payout)
		end
	end)

	return create("TextButton")({
		Name = "Payout",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function(): UDim2
			local middle = layout().middle
			return UDim2.fromOffset(middle.X, middle.Y)
		end,
		Size = function(): UDim2
			local size = layout().size
			return UDim2.fromOffset(size.X, size.Y)
		end,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = function(): boolean
			return shown() ~= nil and canShow()
		end,
		Activated = function()
			shown(nil)
		end,
		create("UIScale")({
			Scale = function(): number
				return layout().scale
			end,
		}),
		Style.panel({
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Radius = 18,
			EdgeThickness = 4,
			pop :: Instance,
			create("Frame")({
				Name = "Summary",
				Size = function(): UDim2
					return if low() then UDim2.new(0, PayoutLayout.SUMMARY, 1, 0) else UDim2.fromScale(1, 1)
				end,
				BackgroundTransparency = 1,
				Style.text({
					Name = "Title",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 12),
					Size = UDim2.new(1, -36, 0, 36),
					Comic = true,
					StrokeThickness = 3,
					TextColor3 = Style.GOLD,
					Text = "Match rewards",
				}),
				Style.text({
					Name = "MatchStats",
					Position = UDim2.fromOffset(12, 49),
					Size = UDim2.new(1, -24, 0, 25),
					StrokeThickness = 1.5,
					Text = function(): string
						local payout = shown()
						local summary = if payout ~= nil then payout.summary else nil
						if summary == nil then
							return ""
						end
						local place = if summary.drew then "Draw" else Payout.ordinal(summary.place)
						return string.format(
							"%s • %ds • %d hits • %d KOs",
							place,
							summary.secondsAlive,
							summary.hitCount,
							summary.knockOffs
						)
					end,
				}),
				create("Frame")({
					Name = "Divider",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 1, 6 - PayoutLayout.FOOT),
					Size = UDim2.new(1, -2 * EDGE, 0, 3),
					BackgroundColor3 = Style.WHITE,
					BackgroundTransparency = 0.4,
					BorderSizePixel = 0,
				}),
				Style.coin(32, {
					Name = "Coin",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 18, 1, -57),
				}),
				Style.text({
					Name = "TotalCoins",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 60, 1, -57),
					Size = UDim2.new(0.5, -60, 0, 34),
					TextXAlignment = Enum.TextXAlignment.Left,
					Comic = true,
					StrokeThickness = 2.5,
					TextColor3 = Style.GOLD,
					Text = function(): string
						local payout = shown()
						return if payout ~= nil then `+{HudText.number(payout.coins)}` else ""
					end,
				}),
				Style.text({
					Name = "TotalXp",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -18, 1, -57),
					Size = UDim2.new(0.5, -18, 0, 34),
					TextXAlignment = Enum.TextXAlignment.Right,
					Comic = true,
					StrokeThickness = 2.5,
					TextColor3 = Style.XP,
					Text = function(): string
						local payout = shown()
						return if payout ~= nil then `+{HudText.number(payout.xp)} XP` else ""
					end,
				}),
				Style.text({
					Name = "NextUnlock",
					Position = UDim2.new(0, 12, 1, -34),
					Size = UDim2.new(1, -24, 0, 24),
					StrokeThickness = 1.5,
					Text = function(): string
						local view = profile()
						if view == nil then
							return ""
						end
						local cheapest: Catalogue.Item? = nil
						local cost = math.huge
						for _, item in Catalogue.all() do
							local price = Catalogue.price(item)
							if price ~= nil and price < cost and not Cosmetics.owns(view.locker, item.id) then
								cheapest, cost = item, price
							end
						end
						if cheapest == nil then
							return "Keep building your collection!"
						end
						local remaining = math.max(0, cost - view.coins)
						return if remaining == 0
							then "Ready to unlock: " .. cheapest.name
							else HudText.number(remaining) .. " coins to " .. cheapest.name
					end,
				}),
			}),
			create("Frame")({
				Name = "Lines",
				AnchorPoint = function(): Vector2
					return Vector2.new(0, if low() then 0.5 else 0)
				end,
				Position = function(): UDim2
					return if low()
						then UDim2.new(0, PayoutLayout.SUMMARY, 0.5, 0)
						else UDim2.fromOffset(EDGE, PayoutLayout.HEAD)
				end,
				Size = function(): UDim2
					local beside = if low() then PayoutLayout.SUMMARY + EDGE else 2 * EDGE
					return UDim2.new(1, -beside, 0, #lines() * PayoutLayout.LINE)
				end,
				BackgroundTransparency = 1,
				create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
				Vide.values(lines, lineView),
			}),
		}),
	})
end

return PayoutPopup
