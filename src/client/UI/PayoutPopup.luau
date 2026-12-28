--!strict

-- The payout pop-up: after a match, once the player is back in the lobby, a small card on the right shows what the
-- match paid them, line by line (taking part, time alive, knock-offs, the place and any bonuses), and the coins and XP
-- in all. It pops in, goes away by itself after Config.hud.payoutSeconds, and a tap closes it sooner. On a phone a long
-- card is drawn a little smaller, so all of it is on the screen. It only shows what the server sent (Net.payout).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Config = require(ReplicatedStorage.Shared.Config)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Net = require(ReplicatedStorage.Shared.Net)
local Payout = require(ReplicatedStorage.Shared.Game.Payout)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

local WIDTH = 330
local LINE_HEIGHT = 28
-- The room to the right edge of the screen, and at least to its bottom.
local RIGHT, UNDER = 14, 6
-- The room for the title above the lines, and for the totals below them.
local TOP = 82
local BOTTOM = 88
-- The card pops in: it starts this much smaller and grows to its size in this many seconds.
local POP_SCALE = 0.6
local POP_SECONDS = 0.25

local function lineView(line: Payout.Line, index: () -> number): Instance
	return create("Frame")({
		Name = "Line",
		LayoutOrder = index,
		Size = UDim2.new(1, 0, 0, LINE_HEIGHT),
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

-- The pop-up, to put on the HUD. `role` says what the player is doing: a payout waits until they are in the lobby with
-- no match running. `area` is the size of the screen in the HUD's units, of which the card keeps `above` free at the top.
local function PayoutPopup(
	role: () -> Role.Role,
	profile: () -> PlayerProfile.View?,
	area: () -> Vector2,
	above: () -> number
): Instance
	local shown = source(nil :: Payout.Payout?)
	local lines = derive(function(): { Payout.Line }
		local payout = shown()
		return if payout ~= nil then payout.lines else {}
	end)
	local function height(): number
		return TOP + #lines() * LINE_HEIGHT + BOTTOM
	end
	-- How much smaller the card is drawn to fit on the screen, and the height of its middle: a little below the middle of
	-- the screen, or higher where it would go off the bottom.
	local fit = derive(function(): number
		return math.clamp((area().Y - above() - UNDER) / height(), 0.5, 1)
	end)
	local function middle(): number
		local half = height() * fit() / 2
		return math.max(above() + half, math.min(0.6 * area().Y, area().Y - UNDER - half))
	end
	-- A payout that arrived while the player was still in the match (the winner's name shows first).
	local pending: Payout.Payout? = nil
	local shownCount = 0
	local pop = create("UIScale")({ Scale = 1 }) :: UIScale

	local function show(payout: Payout.Payout)
		shownCount += 1
		local mine = shownCount
		shown(payout)
		local size = Vide.untrack(fit)
		pop.Scale = POP_SCALE * size
		TweenService
			:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = size })
			:Play()
		task.delay(Config.hud.payoutSeconds, function()
			if shownCount == mine then
				shown(nil)
			end
		end)
	end

	Vide.cleanup(Net.payout:connect(function(payout: Payout.Payout)
		if role() == Role.Lobby then
			show(payout)
		else
			pending = payout
		end
	end))
	Vide.effect(function()
		local payout = pending
		if role() == Role.Lobby and payout ~= nil then
			pending = nil
			show(payout)
		end
	end)

	return create("TextButton")({
		Name = "Payout",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = function(): UDim2
			return UDim2.new(1, -RIGHT, 0, middle())
		end,
		Size = function(): UDim2
			return UDim2.fromOffset(WIDTH, height())
		end,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = function(): boolean
			return shown() ~= nil and role() == Role.Lobby
		end,
		Activated = function()
			shown(nil)
		end,
		pop :: Instance,
		Style.panel({
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Radius = 18,
			EdgeThickness = 4,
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
				Name = "Lines",
				Position = UDim2.fromOffset(18, TOP),
				Size = function(): UDim2
					return UDim2.new(1, -36, 0, #lines() * LINE_HEIGHT)
				end,
				BackgroundTransparency = 1,
				create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
				Vide.values(lines, lineView),
			}),
			create("Frame")({
				Name = "Divider",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 1, 6 - BOTTOM),
				Size = UDim2.new(1, -36, 0, 3),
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
	})
end

return PayoutPopup
