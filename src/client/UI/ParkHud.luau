--!strict

-- Punch Park on screen: while a round runs, a bar shows the points so far and the seconds left; when it ends, the score
-- shows for a moment, with "New best!" when it beat the player's best, and the coins the round paid (or that the daily
-- coin limit is reached). It only shows what the server says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudText = require(ReplicatedStorage.Shared.Game.HudText)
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

-- Puts Punch Park's bar on this player's screen. Returns a function that takes it away.
function ParkHud.mount(playerGui: Instance): () -> ()
	return Vide.mount(function()
		local endsAt = source(0)
		local score = source(0)
		local player = game:GetService("Players").LocalPlayer
		local function title(): string
			local mode = player:GetAttribute("ParkGame")
			return if typeof(mode) == "string" then mode else "PUNCH PARK"
		end
		local gameTitle = source(title())
		Vide.cleanup(player:GetAttributeChangedSignal("ParkGame"):Connect(function()
			gameTitle(title())
			-- Point toward the board once at the start. Leave zoom, camera controls and first-person players alone.
			local park = Workspace:FindFirstChild("PunchPark")
			local camera = Workspace.CurrentCamera
			local body = player.Character
			local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
			if
				not park
				or not root
				or not root:IsA("BasePart")
				or not camera
				or camera.CameraType ~= Enum.CameraType.Custom
			then
				return
			end
			if (camera.Focus.Position - camera.CFrame.Position).Magnitude < 2 then
				return
			end
			for _, station in park:GetChildren() do
				local pad = station:FindFirstChild("Deck")
				local board = station:FindFirstChild("Marquee")
				if
					player:GetAttribute("ParkGame")
					and pad
					and pad:IsA("BasePart")
					and board
					and board:IsA("BasePart")
					and (root.Position - pad.Position).Magnitude < 17
				then
					local toward = (board.Position - pad.Position) * Vector3.new(1, 0, 1)
					if toward.Magnitude > 1 then
						local aim = root.Position + Vector3.yAxis * 1.6
						local pitch = if station.Name == "GloveSurvival" then 13 else 8
						camera.CFrame = CFrame.lookAt(aim - toward.Unit * 11 + Vector3.yAxis * pitch, aim)
					end
				end
			end
		end))
		local status = source("")
		Vide.cleanup(player:GetAttributeChangedSignal("ParkStatus"):Connect(function()
			local value = player:GetAttribute("ParkStatus")
			status(if typeof(value) == "string" then value else "")
		end))
		local secondsLeft = source(0)
		local result = source(nil :: Result?)

		Vide.cleanup(Net.parkRound:connect(function(ends: number, points_: number)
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
					Text = status,
					TextColor3 = Color3.fromRGB(120, 248, 213),
				}),
				BackgroundColor3 = Style.PANEL,
				BackgroundTransparency = 0.25,
				Visible = function(): boolean
					return secondsLeft() > 0
				end,
				Style.corner(14),
				Style.text({
					Name = "Title",
					Position = UDim2.fromOffset(12, 4),
					Size = UDim2.new(0.4, -12, 0, 26),
					TextColor3 = Style.GOLD,
					Text = function(): string
						return gameTitle()
					end,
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
					return result() ~= nil
				end,
				Style.corner(16),
				Style.text({
					Name = "Score",
					Position = UDim2.fromOffset(12, 8),
					Size = UDim2.new(1, -24, 0, 46),
					Text = function(): string
						local shown = result()
						return if shown ~= nil then `Round over! {points(shown.score)}` else ""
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
