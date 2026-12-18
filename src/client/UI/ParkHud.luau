--!strict

-- Punch Park on screen: while a round runs, a bar shows the points so far and the seconds left; when it ends, the score
-- shows for a moment, with "New best!" when it beat the player's best. It only shows what the server says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source

-- How long the score of a finished round stays on screen, in seconds.
local RESULT_SECONDS = 4

type Result = {
	score: number,
	best: number,
	beaten: boolean,
}

local ParkHud = {}

local function points(count: number): string
	return if count == 1 then "1 point" else `{count} points`
end

-- Puts Punch Park's bar on this player's screen. Returns a function that takes it away.
function ParkHud.mount(playerGui: Instance): () -> ()
	return Vide.mount(function()
		local endsAt = source(0)
		local score = source(0)
		local secondsLeft = source(0)
		local result = source(nil :: Result?)

		Vide.cleanup(Net.parkRound:connect(function(ends: number, points_: number)
			endsAt(ends)
			score(points_)
			if ends > 0 then
				result(nil)
			end
		end))
		Vide.cleanup(Net.parkResult:connect(function(final: number, best: number, beaten: boolean)
			endsAt(0)
			local shown: Result = { score = final, best = best, beaten = beaten }
			result(shown)
			task.delay(RESULT_SECONDS, function()
				if result() == shown then
					result(nil)
				end
			end)
		end))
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
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,

			-- Under the banner at the top, clear of the tutorial prompt and the spectating bar at the bottom.
			create("Frame")({
				Name = "Round",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 80),
				Size = UDim2.fromOffset(420, 54),
				BackgroundColor3 = Style.PANEL,
				BackgroundTransparency = 0.25,
				Visible = function(): boolean
					return secondsLeft() > 0
				end,
				Style.corner(14),
				Style.text({
					Name = "Title",
					Position = UDim2.fromOffset(12, 9),
					Size = UDim2.new(0.4, -12, 0, 36),
					TextColor3 = Style.GOLD,
					Text = "PUNCH PARK",
				}),
				Style.text({
					Name = "Score",
					Position = UDim2.new(0.4, 0, 0, 9),
					Size = UDim2.new(0.35, 0, 0, 36),
					Text = function(): string
						return points(score())
					end,
				}),
				Style.text({
					Name = "Time",
					Position = UDim2.new(0.75, 0, 0, 9),
					Size = UDim2.new(0.25, -12, 0, 36),
					Text = function(): string
						return `{secondsLeft()}s`
					end,
				}),
			}),

			create("Frame")({
				Name = "Result",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.47),
				Size = UDim2.fromOffset(380, 96),
				BackgroundColor3 = Style.PANEL,
				BackgroundTransparency = 0.15,
				Visible = function(): boolean
					return result() ~= nil
				end,
				Style.corner(16),
				Style.text({
					Name = "Score",
					Position = UDim2.fromOffset(12, 8),
					Size = UDim2.new(1, -24, 0, 46),
					Text = function(): string
						local shown = result()
						return if shown ~= nil then `Time's up! {points(shown.score)}` else ""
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
			}),
		}) :: ScreenGui
	end, playerGui)
end

return ParkHud
