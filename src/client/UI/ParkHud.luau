--!strict

-- Punch-a-Pop on screen: while a round runs, a bar at the bottom shows the points so far, what the last punch was worth
-- and the seconds left; when it ends, the score shows for a moment, with "New best!" when it beat the player's best, and
-- the coins the round paid (or that the daily coin limit is reached). It only shows what the server says, and only in
-- the lobby.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Net = require(ReplicatedStorage.Shared.Net)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source

-- How long the score of a finished round stays on screen, in seconds (a new round takes it away sooner).
local RESULT_SECONDS = 4
local STATUS_COLOR = Color3.fromRGB(120, 248, 213)

type Result = {
	score: number,
	best: number,
	beaten: boolean,
	coins: number,
	capped: boolean,
}

local ParkHud = {}

local function points(count: number): string
	return if count == 1 then "1 point" else `{count} points`
end

-- What the round paid, in words: "+4 coins", or why it paid less.
local function coinWords(result: Result): string
	if result.coins > 0 then
		local paid = if result.coins == 1 then "+1 coin" else `+{HudText.number(result.coins)} coins`
		return if result.capped then `{paid} (daily limit reached)` else paid
	end
	return if result.capped then "Daily coin limit reached" else ""
end

-- What the bar says under the score after a punch that was worth this much (0: the round just started).
local function statusWords(gained: number): string
	if gained <= 0 then
		return "First punch wins the pop!"
	end
	return if gained >= Config.lobbyActivities.popGoldPoints then `GOLDEN POP! +{gained}` else `POP! +{gained}`
end

-- Puts Punch-a-Pop's bar on this player's screen. `myRole` says what the player is doing (see MyRole). Returns a function
-- that takes it away.
function ParkHud.mount(playerGui: Instance, myRole: () -> Role.Role): () -> ()
	return Vide.mount(function()
		local role = VideCharm.useAtom(myRole)
		local function inLobby(): boolean
			return role() == Role.Lobby or role() == Role.Sidelined
		end
		local endsAt = source(0)
		local score = source(0)
		-- What the last punch was worth.
		local gained = source(0)
		local secondsLeft = source(0)
		local result = source(nil :: Result?)

		Vide.cleanup(Net.parkRound:connect(function(ends: number, points_: number)
			gained(if ends == endsAt() then points_ - score() else 0)
			endsAt(ends)
			score(points_)
			if ends > 0 then
				result(nil)
			end
		end))
		local function onResult(final: number, best: number, beaten: boolean, coins: number, capped: boolean)
			endsAt(0)
			local shown: Result = { score = final, best = best, beaten = beaten, coins = coins, capped = capped }
			result(shown)
			task.delay(RESULT_SECONDS, function()
				if result() == shown then
					result(nil)
				end
			end)
		end
		Vide.cleanup(Net.parkResult:connect(onResult))
		-- The seconds left, counted down by this screen from the end time the server gave.
		Vide.cleanup(RunService.Heartbeat:Connect(function()
			local ends = endsAt()
			local left = if ends > 0 then ParkRules.secondsLeft(ends, Workspace:GetServerTimeNow()) else 0
			if left ~= secondsLeft() then
				secondsLeft(left)
			end
		end))

		return create("ScreenGui")({
			Name = "ParkHud",
			Enabled = (function()
				local function showing(): boolean
					return playerGui:GetAttribute("MenuVisible") ~= true
				end
				local visible = source(showing())
				Vide.cleanup(playerGui:GetAttributeChangedSignal("MenuVisible"):Connect(function()
					visible(showing())
				end))
				return visible
			end)(),
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,

			-- Keep the targets and approaching punches visible.
			create("Frame")({
				Name = "Round",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -14),
				Size = UDim2.new(0.44, 0, 0, 63),
				create("UISizeConstraint")({ MaxSize = Vector2.new(438, 63) }),
				Style.text({
					Name = "Status",
					Position = UDim2.fromOffset(8, 33),
					Size = UDim2.new(1, -16, 0, 24),
					Text = function(): string
						return statusWords(gained())
					end,
					TextColor3 = function(): Color3
						return if gained() >= Config.lobbyActivities.popGoldPoints then Style.GOLD else STATUS_COLOR
					end,
				}),
				BackgroundColor3 = Style.PANEL,
				BackgroundTransparency = 0.25,
				Visible = function(): boolean
					return inLobby() and secondsLeft() > 0
				end,
				Style.corner(14),
				Style.text({
					Name = "Title",
					Position = UDim2.fromOffset(12, 4),
					Size = UDim2.new(0.4, -12, 0, 26),
					TextColor3 = Style.GOLD,
					Text = "PUNCH-A-POP",
				}),
				Style.text({
					Name = "Score",
					Position = UDim2.new(0.4, 0, 0, 4),
					Size = UDim2.new(0.35, 0, 0, 36),
					Text = function(): string
						return points(score())
					end,
				}),
				Style.text({
					Name = "Time",
					Position = UDim2.new(0.75, 0, 0, 4),
					Size = UDim2.new(0.25, -12, 0, 26),
					Text = function(): string
						return `{secondsLeft()}s`
					end,
				}),
			}),

			create("Frame")({
				Name = "Result",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.47),
				Size = function(): UDim2
					local shown = result()
					return UDim2.fromOffset(380, if shown ~= nil and coinWords(shown) ~= "" then 128 else 96)
				end,
				BackgroundColor3 = Style.PANEL,
				BackgroundTransparency = 0.15,
				Visible = function(): boolean
					return inLobby() and result() ~= nil
				end,
				Style.corner(16),
				Style.text({
					Name = "Score",
					Position = UDim2.fromOffset(12, 8),
					Size = UDim2.new(1, -24, 0, 46),
					Text = function(): string
						local shown = result()
						return if shown ~= nil then `Round ended! {points(shown.score)}` else ""
					end,
				}),
				Style.text({
					Name = "Best",
					Position = UDim2.fromOffset(12, 58),
					Size = UDim2.new(1, -24, 0, 28),
					StrokeThickness = 1.5,
					TextColor3 = function(): Color3
						local shown = result()
						return if shown ~= nil and shown.beaten then Style.GOLD else Style.WHITE
					end,
					Text = function(): string
						local shown = result()
						if shown == nil then
							return ""
						end
						return if shown.beaten then "New best!" else `Your best: {points(shown.best)}`
					end,
				}),
				Style.text({
					Name = "Coins",
					Position = UDim2.fromOffset(12, 90),
					Size = UDim2.new(1, -24, 0, 28),
					StrokeThickness = 1.5,
					TextColor3 = Style.GOLD,
					Text = function(): string
						local shown = result()
						return if shown ~= nil then coinWords(shown) else ""
					end,
				}),
			}),
		}) :: ScreenGui
	end, playerGui)
end

return ParkHud
