--!strict

-- The knock-off feed on the right of the screen: "Anna knocked Ben off!" (red), "Ben fell off!" (orange) and "Ben
-- left the match" (grey), as the server reports them (Net.feed). The newest line comes in at the bottom with a pop;
-- each line stays Config.hud.feedSeconds and fades away, and at most Config.hud.feedLines show at once. Where it stands
-- depends on the screen (see Hud). Once the player is back in the lobby after a match, it makes room for what the match
-- paid them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Feed = require(ReplicatedStorage.Shared.Game.Feed)
local Net = require(ReplicatedStorage.Shared.Net)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Style)

local create = Vide.create

-- Where the feed stands, and what fits there.
export type Place = {
	-- Its top right corner.
	position: UDim2,
	-- The most lines at once.
	lines: number,
	-- The widest a line may be, in the HUD's units. Longer words are cut off with dots.
	widest: number,
}

type Line = {
	text: string,
	kind: Feed.Kind,
	-- Counts up, so the oldest line stands on top.
	order: number,
}

local WIDTH = 420
local LINE_HEIGHT = 32
local LINE_EDGE = 14
local TEXT_SIZE = 20
local POP_SECONDS = 0.2
local FADE_SECONDS = 0.4

local function colorOf(kind: Feed.Kind): Color3
	if kind == "KnockedOff" then
		return Style.RED
	elseif kind == "Fell" then
		return Style.ORANGE
	end
	return Style.GREY
end

-- Fades a line and everything on it away.
local function fadeOut(line: Instance)
	local info = TweenInfo.new(FADE_SECONDS)
	for _, part in line:GetDescendants() do
		if part:IsA("TextLabel") then
			TweenService:Create(part, info, { TextTransparency = 1 }):Play()
		elseif part:IsA("UIStroke") then
			TweenService:Create(part, info, { Transparency = 1 }):Play()
		elseif part:IsA("Frame") then
			TweenService:Create(part, info, { BackgroundTransparency = 1 }):Play()
		end
	end
end

local function lineView(line: Line, widest: () -> number): Frame
	local pop = create("UIScale")({ Scale = 0.6 }) :: UIScale
	local panel = Style.panel({
		Name = "FeedLine",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(0, LINE_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = colorOf(line.kind),
		Radius = LINE_HEIGHT // 2,
		EdgeThickness = 2,
		pop,
		create("UIPadding")({ PaddingLeft = UDim.new(0, LINE_EDGE), PaddingRight = UDim.new(0, LINE_EDGE) }),
		create("TextLabel")({
			Name = "Words",
			Size = UDim2.fromOffset(0, LINE_HEIGHT),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = Style.FONT,
			Text = line.text,
			TextColor3 = Style.WHITE,
			TextSize = TEXT_SIZE,
			TextTruncate = Enum.TextTruncate.AtEnd,
			create("UISizeConstraint")({
				MaxSize = function(): Vector2
					return Vector2.new(math.max(0, widest() - 2 * LINE_EDGE), LINE_HEIGHT)
				end,
			}),
			create("UIStroke")({ Color = Style.OUTLINE, Thickness = 2 }),
		}),
	})
	local slot = create("Frame")({
		Name = "FeedSlot",
		LayoutOrder = line.order,
		Size = UDim2.new(1, 0, 0, LINE_HEIGHT),
		BackgroundTransparency = 1,
		panel,
	}) :: Frame
	TweenService:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(math.max(Config.hud.feedSeconds - FADE_SECONDS, 0), function()
		if panel.Parent ~= nil then
			fadeOut(panel)
		end
	end)
	return slot
end

-- The feed, which stands at `place` and shows while `visible`.
local function KillFeed(visible: () -> boolean, place: () -> Place): Frame
	local lines = Vide.source({} :: { Line })
	-- The newest ones, as many as fit.
	local shown = Vide.derive(function(): { Line }
		local list = lines()
		return table.move(list, math.max(1, #list - place().lines + 1), #list, 1, {})
	end)
	local count = 0

	Vide.cleanup(Net.feed:connect(function(event: Feed.Event)
		count += 1
		local line: Line = { text = Feed.line(event), kind = event.kind, order = count }
		local list = table.clone(lines())
		table.insert(list, line)
		while #list > Config.hud.feedLines do
			table.remove(list, 1)
		end
		lines(list)
		task.delay(Config.hud.feedSeconds, function()
			local now = table.clone(lines())
			local at = table.find(now, line)
			if at ~= nil then
				table.remove(now, at)
				lines(now)
			end
		end)
	end))

	return create("Frame")({
		Name = "KillFeed",
		AnchorPoint = Vector2.new(1, 0),
		Position = function(): UDim2
			return place().position
		end,
		Size = function(): UDim2
			return UDim2.fromOffset(math.min(WIDTH, place().widest), 0)
		end,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = visible,
		create("UIListLayout")({
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
		}),
		Vide.values(shown, function(line: Line): Frame
			return lineView(line, function(): number
				return place().widest
			end)
		end),
	}) :: Frame
end

return KillFeed
