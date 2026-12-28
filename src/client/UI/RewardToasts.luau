--!strict

-- The reward pop-ups in the lobby (stage 9): after a match (or when the premium pass is bought), a pop-up at the top of
-- the screen for each quest done, the weekly box earned, each Battle Pass tier reached and what it gave, and each title
-- earned (the coins of several pass tiers come in one). They are the last in the HUD's column at the top. They wait until
-- the player is back in the lobby with no window open and nothing big in the middle of the screen, show
-- Config.hud.toastsAtOnce at a time, each for Config.hud.toastSeconds, and a tap closes one sooner. The rewards are
-- already the player's: the pop-ups only say so.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local RewardNotes = require(ReplicatedStorage.Shared.Game.RewardNotes)
local Vide = require(ReplicatedStorage.Packages.Vide)
local BoxArt = require(script.Parent.BoxArt)
local ItemArt = require(script.Parent.ItemArt)
local OfferArt = require(script.Parent.OfferArt)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source

-- A pop-up's height and its picture's size, and the gap between two pop-ups.
local HEIGHT = 64
local PICTURE = 52
local GAP = 8
-- A pop-up pops in: it starts this much smaller and grows to its size in this many seconds.
local POP_SCALE = 0.6
local POP_SECONDS = 0.25

-- A pop-up on the screen. (Each is its own table, so the screen can tell two alike apart.)
type Shown = {
	toast: RewardNotes.Toast,
	order: number,
}

-- The headline's colour: green for a quest, orange for the box, gold for the pass and for a title, and the rarity's
-- colour for an item (white for a common one, whose grey would be hard to read).
local function headlineColor(toast: RewardNotes.Toast): Color3
	local kind = toast.kind
	if kind == "Quest" then
		return Style.GREEN
	elseif kind == "QuestSet" or kind == "BoughtBoost" then
		return Style.ORANGE
	end
	local showsItem = kind == "PassItem" or kind == "BoughtItem"
	local item = if showsItem and toast.item ~= nil then Catalogue.item(toast.item) else nil
	if item == nil then
		return Style.GOLD
	end
	return if item.rarity == "Common" then Style.WHITE else Catalogue.rarityColor(item.rarity)
end

-- The picture on the left: a tick for a quest, the box, the tier's number, a coin, the boost's badge, the premium
-- pass's star, or the item or title.
local function picture(toast: RewardNotes.Toast): Instance
	local holder = create("Frame")({
		Name = "Picture",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(PICTURE, PICTURE),
		BackgroundTransparency = 1,
	})
	local kind = toast.kind
	if kind == "Quest" then
		Style.tick(PICTURE - 10, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}).Parent =
			holder
	elseif kind == "QuestSet" then
		BoxArt.draw(PICTURE).Parent = holder
	elseif kind == "PassCoins" or kind == "PremiumCoins" then
		Style.coin(PICTURE - 14, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}).Parent =
			holder
	elseif kind == "BoughtCoins" then
		OfferArt.coins(PICTURE, 3).Parent = holder
	elseif kind == "BoughtBoost" then
		OfferArt.boost(PICTURE - 6).Parent = holder
	elseif kind == "BoughtPremium" then
		OfferArt.premium(PICTURE + 4).Parent = holder
	elseif kind == "Tier" then
		Style.panel({
			Name = "Tier",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Style.GOLD,
			Radius = PICTURE // 2,
			Style.text({
				Position = UDim2.fromOffset(6, 10),
				Size = UDim2.new(1, -12, 1, -20),
				Comic = true,
				StrokeThickness = 2,
				Text = tostring(toast.tier),
			}),
		}).Parent =
			holder
	else
		local item = if toast.item ~= nil then Catalogue.item(toast.item) else nil
		create("Frame")({
			Name = "Glow",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if item ~= nil then Catalogue.rarityColor(item.rarity) else Style.GREY,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		}).Parent =
			holder
		local art = create("Frame")({
			Name = "Art",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.84, 0.84),
			BackgroundTransparency = 1,
		})
		ItemArt.draw(item, PICTURE).Parent = art
		art.Parent = holder
	end
	return holder
end

-- The pop-ups, to put on the HUD. `canShow` says when they may show (in the lobby, with no window open), and `width` how
-- wide they are. Set where they go with the props.
local function RewardToasts(canShow: () -> boolean, width: () -> number, props: { [any]: any }): Instance
	local waiting: { RewardNotes.Toast } = {}
	local shown = source({} :: { Shown })
	local count = 0

	local function remove(entry: Shown)
		local list = table.clone(shown())
		local index = table.find(list, entry)
		if index ~= nil then
			table.remove(list, index)
			shown(list)
		end
	end

	-- Shows the next pop-ups that are waiting, while there is room.
	local function showNext()
		if not canShow() then
			return
		end
		local list = table.clone(shown())
		local added = false
		while #list < Config.hud.toastsAtOnce and #waiting > 0 do
			count += 1
			local entry: Shown = { toast = table.remove(waiting, 1) :: RewardNotes.Toast, order = count }
			table.insert(list, entry)
			added = true
			task.delay(Config.hud.toastSeconds, function()
				remove(entry)
				showNext()
			end)
		end
		if added then
			shown(list)
		end
	end

	Vide.cleanup(Net.rewards:connect(function(notes: { RewardNotes.Note })
		for _, toast in RewardNotes.toasts(notes) do
			table.insert(waiting, toast)
		end
		showNext()
	end))
	Vide.effect(function()
		if canShow() then
			Vide.untrack(showNext)
		end
	end)

	local function view(entry: Shown): Instance
		local toast = entry.toast
		local pop = create("UIScale")({ Scale = POP_SCALE }) :: UIScale
		TweenService:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		return create("TextButton")({
			Name = "Toast",
			LayoutOrder = entry.order,
			Size = function(): UDim2
				return UDim2.fromOffset(width(), HEIGHT)
			end,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			Activated = function()
				remove(entry)
				showNext()
			end,
			pop :: Instance,
			Style.panel({
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Radius = 16,
				EdgeThickness = 3,
				picture(toast),
				Style.text({
					Name = "Headline",
					Position = UDim2.fromOffset(PICTURE + 18, 6),
					Size = UDim2.new(1, -(PICTURE + 30), 0, 28),
					TextXAlignment = Enum.TextXAlignment.Left,
					Comic = true,
					StrokeThickness = 2.5,
					TextColor3 = headlineColor(toast),
					Text = toast.headline,
				}),
				Style.text({
					Name = "Line",
					Position = UDim2.fromOffset(PICTURE + 18, 36),
					Size = UDim2.new(1, -(PICTURE + 30), 0, 20),
					TextXAlignment = Enum.TextXAlignment.Left,
					StrokeThickness = 1.5,
					Text = toast.line,
				}),
			}),
		})
	end

	props.Name = "RewardToasts"
	props.Size = function(): UDim2
		return UDim2.fromOffset(width(), math.max(0, #shown() * (HEIGHT + GAP) - GAP))
	end
	props.BackgroundTransparency = 1
	props.Visible = canShow
	table.insert(
		props,
		create("UIListLayout")({
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, GAP),
		})
	)
	table.insert(props, Vide.values(shown, view) :: any)
	return create("Frame")(props)
end

return RewardToasts
