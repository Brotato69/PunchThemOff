--!strict

-- What the player sees on screen in the lobby and during a match, in the comic-book style. In the middle at the top is a
-- column of the banner (the countdown, how many players are ready, and how a knocked-off player went out), the "players
-- left" badge during a fight, the AFK switch, the message about being AFK, a reward earned in the lobby and the reward
-- pop-ups after a match. At the top left are the coins with the active bonuses; below them the lobby's three buttons
-- (Shop, Locker and Rewards) and a small gear for the settings, each with its window. In the middle are the big 3-2-1,
-- "GO!" and winner (each pops in), and on the right the knock-off feed and the payout pop-up. At the bottom are the
-- tutorial prompt and the spectating bar with the Back to lobby button.
--
-- The three buttons wait until a new player had their first fight or finished the tutorial, and they make room while the
-- player plays Punch-a-Pop (see UiNavigation). The HUD only shows the state it is given and never changes the game: its
-- buttons ask the server.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local BoostRules = require(ReplicatedStorage.Shared.Game.BoostRules)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local Feed = require(ReplicatedStorage.Shared.Game.Feed)
local FriendBonus = require(ReplicatedStorage.Shared.Game.FriendBonus)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local UiNavigation = require(ReplicatedStorage.Shared.Game.UiNavigation)
local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local PopBusy = require(script.Parent.Parent.Lobby.PopBusy)
local Settings = require(script.Parent.Parent.Settings)
local Spectator = require(script.Parent.Parent.Spectate.Spectator)
local Sync = require(script.Parent.Parent.Sync)
local BattlePassWindow = require(script.Parent.BattlePassWindow)
local Clock = require(script.Parent.Clock)
local Focus = require(script.Parent.Focus)
local KillFeed = require(script.Parent.KillFeed)
local LockerWindow = require(script.Parent.LockerWindow)
local PayoutPopup = require(script.Parent.PayoutPopup)
local QuestsWindow = require(script.Parent.QuestsWindow)
local RewardsWindow = require(script.Parent.RewardsWindow)
local RewardToasts = require(script.Parent.RewardToasts)
local SettingsWindow = require(script.Parent.SettingsWindow)
local ShopWindow = require(script.Parent.ShopWindow)
local Style = require(script.Parent.Style)
local WeeklyShowcase = require(script.Parent.WeeklyShowcase)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

local text = Style.text
local panel = Style.panel
local button = Style.button
local AFK_ON = Style.ORANGE
local AFK_OFF = Color3.fromRGB(120, 139, 184)
-- How long the "you are now AFK" message stays, in seconds.
local NOTICE_SECONDS = 6
-- The big words in the middle pop in: they start this much bigger and shrink to their size in this many seconds.
local CENTER_POP_SCALE = 1.8
local CENTER_POP_SECONDS = 0.3
-- The room above everything at the top, and between the parts of the column in the middle there.
local TOP = 6
local TOP_GAP = 8
-- The coins, with the active bonuses as words under them.
local COINS_WIDTH = 196
local BONUS_HEIGHT = 22
local COIN_POP_SCALE = 1.25
local COIN_POP_SECONDS = 0.3
-- The buttons on the left stand in a column, in this order, with the gear below them: in the middle of the screen's
-- height, but never higher than just below the coins with both bonuses.
local COLUMN = { "Shop", "Locker", "Rewards" }
local BUTTON_SIZE = Style.MENU_SIZE
local BUTTON_GAP = 10
local COLUMN_LEFT = 12
local COLUMN_HIGHEST = 108
local GEAR = 48
-- On a short screen (a phone held sideways, see UiScale.isShort) the gear stands beside the coins and the AFK switch
-- beside the banner, both big enough for a thumb, so all of it fits in one row at the top.
local SHORT_GEAR = 56
local SHORT_GEAR_LEFT = COLUMN_LEFT + COINS_WIDTH + BUTTON_GAP
local AFK_SIZE = Vector2.new(144, 40)
local SHORT_AFK_SIZE = Vector2.new(144, 48)
-- The banner: as wide as the coins (and the gear) beside it allow.
local BANNER_HEIGHT = 66
local BANNER_NARROWEST, BANNER_WIDEST = 240, 440
-- The badge that counts the players left.
local BADGE_SIZE = Vector2.new(210, 40)
-- The big words in the middle: their middle is this far down the screen, and they are this tall.
local CENTER_AT = 0.3
local CENTER_HEIGHT = 120
-- The knock-off feed's room on its right, and its most lines on a short screen, where it stands in the top right corner.
local FEED_RIGHT = 14
local SHORT_FEED_LINES = 2
-- The rewards at the top: as wide as the payout pop-up beside them allows (which is this wide with its room). On a short
-- screen it is not beside them but at the bottom.
local REWARD_NARROWEST, REWARD_WIDEST = 250, 440
local PAYOUT_ROOM = 352
-- On a tablet, the punch and jump buttons take this much of the bottom right corner, in pixels: the payout stays above it.
local THUMB_ROOM = 240
-- The message about being AFK: this wide where the buttons on the left leave the room.
local NOTICE_WIDEST = 520

local Hud = {}

-- How to punch, for the device the player is using.
local function punchHint(input: Enum.PreferredInput): string
	if input == Enum.PreferredInput.Touch then
		return "Tap the PUNCH button"
	elseif input == Enum.PreferredInput.Gamepad then
		return "Press X or the right trigger to punch"
	end
	return "Click, or press F, to punch"
end

-- The colour of the big words: yellow numbers, a green "GO!", a gold winner, and white for a draw or nobody.
local function centerColor(phase: Phase.Phase, winnerName: string, draw: boolean): Color3
	if phase == Phase.Intro then
		return Style.YELLOW
	elseif phase == Phase.Fight then
		return Style.GREEN
	elseif phase == Phase.Winner and not draw and winnerName ~= "" then
		return Style.GOLD
	end
	return Style.WHITE
end

-- Puts the HUD on this player's screen. `role` says what the player is doing (see MyRole). Returns a function that
-- takes it away.
function Hud.mount(
	playerGui: Instance,
	store: MatchStore.MatchStore,
	personal: Sync.Personal,
	spectator: Spectator.Spectator,
	myRole: () -> Role.Role,
	settings: Settings.Settings
): () -> ()
	return Vide.mount(function()
		local phase = VideCharm.useAtom(store.phase)
		local secondsLeft = VideCharm.useAtom(store.secondsLeft)
		local waitingCount = VideCharm.useAtom(store.waitingCount)
		local winnerName = VideCharm.useAtom(store.winnerName)
		local draw = VideCharm.useAtom(store.draw)
		local alive = VideCharm.useAtom(store.alive)
		local afk = VideCharm.useAtom(personal.afk)
		local profile = VideCharm.useAtom(personal.profile)
		local watching = VideCharm.useAtom(spectator.watching)
		local watchedName = VideCharm.useAtom(spectator.name)
		local canSwitch = VideCharm.useAtom(spectator.canSwitch)

		local role = VideCharm.useAtom(myRole)

		-- "GO!" shows for a moment when the fight starts.
		local go = source(false)
		Vide.effect(function()
			if phase() ~= Phase.Fight then
				go(false)
				return
			end
			go(true)
			local hide = task.delay(Config.match.goShownFor, function()
				go(false)
			end)
			Vide.cleanup(function()
				task.cancel(hide)
			end)
		end)

		-- How this player went out of the match ("Anna knocked you off!"), from the knock-off feed. Forgotten once they
		-- are back in the lobby or in a new fight.
		local outMessage = source("")
		local myId = Players.LocalPlayer.UserId
		Vide.cleanup(Net.feed:connect(function(event: Feed.Event)
			local message = Feed.messageFor(event, myId)
			if message ~= nil then
				outMessage(message)
			end
		end))
		Vide.effect(function()
			local now = role()
			if now == Role.Lobby or now == Role.Fighting then
				outMessage("")
			end
		end)

		local words = derive(function(): HudText.Text
			return HudText.describe({
				phase = phase() :: Phase.Phase,
				role = role() :: Role.Role,
				secondsLeft = secondsLeft(),
				waitingCount = waitingCount(),
				minPlayers = Config.match.minPlayers,
				winnerName = winnerName(),
				draw = draw(),
				afk = afk(),
				go = go(),
				outMessage = outMessage(),
			})
		end)

		-- The big words pop in whenever they change.
		local center = derive(function(): string
			return words().center
		end)
		local centerPop = create("UIScale")({ Scale = 1 }) :: UIScale
		Vide.effect(function()
			if center() == "" then
				return
			end
			centerPop.Scale = CENTER_POP_SCALE
			TweenService:Create(
				centerPop,
				TweenInfo.new(CENTER_POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end)

		local aliveCount = derive(function(): number
			local count = 0
			for _ in alive() do
				count += 1
			end
			return count
		end)

		local preferredInput = source(UserInputService.PreferredInput)
		Vide.cleanup(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			preferredInput(UserInputService.PreferredInput)
		end))

		local localPlayer = Players.LocalPlayer
		local inLobby = derive(function(): boolean
			local now = role()
			return now == Role.Lobby or now == Role.Sidelined
		end)

		-- The tutorial: a new player who has their own training dummy is asked to punch it, and sees the punches count
		-- (nil: they have no dummy).
		local function readHits(): number?
			local hits = localPlayer:GetAttribute(LobbyActivityRules.TUTORIAL_ATTRIBUTE)
			return if typeof(hits) == "number" then hits else nil
		end
		local tutorialHits = source(readHits())
		Vide.cleanup(localPlayer:GetAttributeChangedSignal(LobbyActivityRules.TUTORIAL_ATTRIBUTE):Connect(function()
			tutorialHits(readHits())
		end))
		local showTutorial = derive(function(): boolean
			local hits = tutorialHits()
			return hits ~= nil and hits < Config.lobbyActivities.tutorialHits and inLobby()
		end)

		-- What the player just earned in the lobby ("DUMMY KNOCK-OFF! +2 coins"), for a moment.
		local lobbyReward = source("")
		local rewardCount = 0
		Vide.cleanup(Net.lobbyReward:connect(function(what: string, coins: number)
			rewardCount += 1
			local mine = rewardCount
			lobbyReward(if coins > 0 then `{what} +{HudText.number(coins)} coins` else what)
			task.delay(Config.lobbyActivities.lobbyToastSeconds, function()
				if rewardCount == mine then
					lobbyReward("")
				end
			end)
		end))

		-- The server switched this player to AFK for doing nothing.
		local afkNotice = source(false)
		local noticeCount = 0
		Vide.cleanup(Net.afkNotice:connect(function()
			noticeCount += 1
			local mine = noticeCount
			afkNotice(true)
			task.delay(NOTICE_SECONDS, function()
				if noticeCount == mine then
					afkNotice(false)
				end
			end)
		end))

		-- The player's data could not be loaded: they are told, and sent out a few seconds later.
		local leavingIn = source(0)
		Vide.cleanup(Net.dataFailed:connect(function()
			if leavingIn() > 0 then
				return
			end
			leavingIn(Config.data.failedNoticeSeconds)
			task.spawn(function()
				while leavingIn() > 1 do
					task.wait(1)
					leavingIn(leavingIn() - 1)
				end
			end)
		end))

		-- How big the screen is, following the camera (a phone can be turned, a window resized).
		local screenSize = source(Vector2.zero)
		local sizeWatch: RBXScriptConnection? = nil
		local function followCamera()
			if sizeWatch ~= nil then
				sizeWatch:Disconnect()
			end
			local camera = Workspace.CurrentCamera
			if camera ~= nil then
				screenSize(camera.ViewportSize)
				sizeWatch = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
					screenSize(camera.ViewportSize)
				end)
			end
		end
		followCamera()
		local cameraSwap = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(followCamera)
		Vide.cleanup(function()
			cameraSwap:Disconnect()
			if sizeWatch ~= nil then
				sizeWatch:Disconnect()
			end
		end)
		local scale = derive(function(): number
			return UiScale.forHeight(screenSize().Y)
		end)
		-- The HUD's drawing area (the screen below Roblox's top bar) in the HUD's own units, for the menu windows.
		local canvas = source(Vector2.zero)
		local area = derive(function(): Vector2
			return canvas() / scale()
		end)

		local short = derive(function(): boolean
			return UiScale.isShort(area())
		end)
		-- How wide the banner is, and how wide the rewards under it are.
		local bannerWidth = derive(function(): number
			local beside = COLUMN_LEFT + COINS_WIDTH + BUTTON_GAP + (if short() then SHORT_GEAR + BUTTON_GAP else 0)
			return math.clamp(area().X - 2 * beside, BANNER_NARROWEST, BANNER_WIDEST)
		end)
		local rewardWidth = derive(function(): number
			local beside = if short() then COLUMN_LEFT + BUTTON_SIZE.X + BUTTON_GAP else PAYOUT_ROOM
			return math.clamp(area().X - 2 * beside, REWARD_NARROWEST, REWARD_WIDEST)
		end)
		-- How far down the column in the middle at the top reaches now, in pixels.
		local columnHeight = source(0)

		local inPark = PopBusy()

		-- A new player who was in a match sees the menus afterwards, even if they skipped the tutorial. This lasts for this
		-- visit, only on their own screen: it pays nothing, and the server still knows the tutorial is not done.
		local enteredMatch = source(false)
		Vide.effect(function()
			if role() == Role.Fighting then
				enteredMatch(true)
			end
		end)

		-- Where each button of the column on the left goes, and the gear under them.
		local columnTop = derive(function(): number
			if short() then
				return COLUMN_HIGHEST
			end
			local height = #COLUMN * (BUTTON_SIZE.Y + BUTTON_GAP) + GEAR
			return math.max(COLUMN_HIGHEST, math.floor((area().Y - height) / 2))
		end)
		local function inColumn(index: number): UDim2
			return UDim2.fromOffset(COLUMN_LEFT, columnTop() + (index - 1) * (BUTTON_SIZE.Y + BUTTON_GAP))
		end
		local function placeOf(name: string): () -> UDim2
			local index = table.find(COLUMN, name) :: number
			return function(): UDim2
				return inColumn(index)
			end
		end

		-- The menus (Shop, Locker, Rewards, the Battle Pass and the Quests that Rewards leads to, and Settings): one window
		-- is open at a time ("" for none).
		local menu = source("")
		local function toggle(name: string)
			menu(if menu() == name then "" else name)
		end
		-- All but Settings open only in the lobby (also while a match runs without the player), once their data is there,
		-- and while their buttons may show (see UiNavigation). Their windows close when the player's match starts.
		local canShop = derive(function(): boolean
			local now = role()
			return profile() ~= nil and (now == Role.Lobby or now == Role.Sidelined)
		end)
		local primaryAllowed = derive(function(): boolean
			local view = profile()
			return UiNavigation.showPrimary(canShop(), view ~= nil and view.tutorialDone, enteredMatch(), inPark())
		end)
		Vide.effect(function()
			if not primaryAllowed() then
				local open = Vide.untrack(menu)
				if open ~= "" and open ~= "Settings" then
					menu("")
				end
			end
		end)
		-- Settings closes as well when the player's match starts; they can open it again during the fight. And a controller's
		-- selection that stays on a button makes A press that button instead of jumping, so it is let go.
		Vide.effect(function()
			if role() ~= Role.Fighting then
				return
			end
			if Vide.untrack(menu) == "Settings" then
				menu("")
			end
			local letGo = task.defer(function()
				GuiService.SelectedObject = nil
			end)
			Vide.cleanup(function()
				if coroutine.status(letGo) == "suspended" then
					task.cancel(letGo)
				end
			end)
		end)
		-- On a touch screen, Roblox's stick and jump button (and the punch button, which follows them) make room while a
		-- window is open: they would lie over its right side. Not during a fight: a player who opens Settings there can
		-- still move and punch. They also go while a knocked-out player watches, who has nothing to move or punch with.
		Vide.effect(function()
			local now = role()
			GuiService.TouchControlsEnabled = now == Role.Fighting or (now ~= Role.Out and menu() == "")
		end)
		-- (Punch-a-Pop's score makes room for a window too, and goes to a corner on a short screen: see ParkHud.)
		Vide.effect(function()
			playerGui:SetAttribute("MenuVisible", menu() ~= "")
		end)
		Vide.effect(function()
			playerGui:SetAttribute("ShortScreen", short())
		end)
		Vide.cleanup(function()
			GuiService.TouchControlsEnabled = true
		end)
		-- On a short or narrow screen an open window needs the room of the coins and the buttons on the left, which then
		-- hide.
		local shopOpen = derive(function(): boolean
			return menu() == "Shop" and primaryAllowed()
		end)
		local leftShows = derive(function(): boolean
			if menu() == "" then
				return true
			elseif short() then
				return false
			end
			local sides = 2 * (COLUMN_LEFT + BUTTON_SIZE.X + 14)
			if shopOpen() then
				return not ShopLayout.of(area()).covers and area().X >= ShopLayout.LARGEST.X + sides
			end
			return area().X >= 780 + sides
		end)
		local showMenus = derive(function(): boolean
			return primaryAllowed() and leftShows()
		end)
		-- On a short screen the bigger windows lie over the banner, which then hides, so its edge does not stick out.
		local bannerCovered = derive(function(): boolean
			local open = menu()
			return short() and open ~= "" and open ~= "Rewards" and open ~= "Settings"
		end)
		-- (During Punch-a-Pop the banner does not say that the match waits for more players.)
		local showBanner = derive(function(): boolean
			return words().title ~= "" and not bannerCovered() and (not inPark() or phase() ~= Phase.Waiting)
		end)
		-- The knock-off feed stands on the right, just lower than the big words in the middle, so a long winner's name never
		-- runs into it. On a short screen the punch and jump buttons need that room: there it stands in the top right
		-- corner, above the big words, beside the badge, and under the banner of a player who is out.
		local feedPlace = derive(function(): KillFeed.Place
			if short() then
				local top = if showBanner() then TOP + BANNER_HEIGHT + TOP_GAP else TOP
				return {
					position = UDim2.new(1, -FEED_RIGHT, 0, top),
					lines = SHORT_FEED_LINES,
					widest = (area().X - BADGE_SIZE.X) / 2 - FEED_RIGHT - TOP_GAP,
				}
			end
			return {
				position = UDim2.new(1, -FEED_RIGHT, CENTER_AT, CENTER_HEIGHT / 2 + TOP_GAP),
				lines = Config.hud.feedLines,
				widest = math.huge,
			}
		end)
		-- (The gear stays in its place when the other buttons are hidden.)
		local settingsParts = SettingsWindow(settings, menu, area, function(): UDim2
			return if short() then UDim2.fromOffset(SHORT_GEAR_LEFT, TOP) else inColumn(#COLUMN + 1)
		end, function(): number
			return if short() then SHORT_GEAR else GEAR
		end, leftShows)
		-- For the dot on Rewards: the player reached a Battle Pass tier they have not looked at yet, or a weekly box waits
		-- to be opened.
		local passNews = derive(function(): boolean
			local view = profile()
			if view == nil then
				return false
			end
			local season = Seasons.numberAt(Workspace:GetServerTimeNow())
			return BattlePass.hasNew(BattlePass.current(view.pass, season))
		end)
		local boxWaiting = derive(function(): boolean
			local view = profile()
			return view ~= nil and view.quests.boxes > 0
		end)
		-- The shop's open tab (one of ShopWindow's, or a category), and the item it shows ("" for none).
		local shopTab = source(ShopWindow.PICKS)
		local shopItem = source("")
		local function openShop(tab: string, itemId: string?)
			if primaryAllowed() then
				shopTab(tab)
				shopItem(itemId or "")
				menu("Shop")
			end
		end

		WeeklyShowcase(function(): boolean
			return primaryAllowed() and menu() == ""
		end, function(id: string)
			openShop(ShopWindow.PICKS, id)
		end)

		-- Where a controller's selection goes when a window opens, and when it closes.
		local function named(name: string): () -> string
			return function(): string
				return name
			end
		end
		Focus.follow(
			function(): Instance?
				return playerGui:FindFirstChild("Hud")
			end,
			menu,
			{
				Shop = {
					button = "ShopButton",
					window = "ShopWindow",
					first = function(): string
						return UiNavigation.section(shopTab())
					end,
				},
				Locker = { button = "LockerButton", window = "LockerWindow", first = named("Glove") },
				Rewards = { button = "RewardsButton", window = "RewardsWindow", first = named("Pass") },
				Pass = { button = "RewardsButton", window = "BattlePassWindow", first = named("Close") },
				Quests = { button = "RewardsButton", window = "QuestsWindow", first = named("Open") },
				Settings = { button = "SettingsButton", window = "SettingsWindow", first = named("Switch") },
			}
		)

		-- The coins, and whether a friend is in the server (the friend bonus).
		local coins = derive(function(): number?
			local view = profile()
			return if view ~= nil then view.coins else nil
		end)
		local coinPop = create("UIScale")({ Scale = 1 }) :: UIScale
		local lastCoins: number? = nil
		Vide.effect(function()
			local now = coins()
			if now ~= nil and lastCoins ~= nil and now > lastCoins then
				coinPop.Scale = COIN_POP_SCALE
				TweenService:Create(
					coinPop,
					TweenInfo.new(COIN_POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				):Play()
			end
			lastCoins = now
		end)
		local hasFriend = source(localPlayer:GetAttribute(FriendBonus.ATTRIBUTE) == true)
		Vide.cleanup(localPlayer:GetAttributeChangedSignal(FriendBonus.ATTRIBUTE):Connect(function()
			hasFriend(localPlayer:GetAttribute(FriendBonus.ATTRIBUTE) == true)
		end))
		-- They show in the lobby, where they matter, but not during Punch-a-Pop.
		local showCoins = derive(function(): boolean
			return coins() ~= nil and inLobby() and not inPark() and leftShows()
		end)
		-- How long the player's coin boost still runs, counted on the server's clock while it shows.
		local boostEndsAt = derive(function(): number
			local view = profile()
			return if view ~= nil then view.boostEndsAt else 0
		end)
		local boostClock = Clock.ticking(function(): boolean
			return showCoins() and primaryAllowed() and boostEndsAt() > 0
		end)
		local boostLeft = derive(function(): number
			local ends = boostEndsAt()
			return if ends > 0 then math.max(0, ends - boostClock()) else 0
		end)

		-- The reward pop-ups show in the lobby when no window is open and nothing big is in the middle of the screen.
		local canShowRewards = derive(function(): boolean
			return primaryAllowed() and menu() == "" and center() == ""
		end)

		local showFriend = derive(function(): boolean
			return showCoins() and primaryAllowed() and hasFriend()
		end)
		local showBoost = derive(function(): boolean
			return showCoins() and primaryAllowed() and boostLeft() > 0
		end)

		-- The AFK switch. A fighter in the running match does not need it, and a player who is not AFK does not need it
		-- during Punch-a-Pop.
		local showAfk = derive(function(): boolean
			return inLobby() and menu() == "" and (not inPark() or afk())
		end)
		local function afkButton(props: { [any]: any }): Instance
			props.Name = "AfkButton"
			props.Selected = afk
			props.BackgroundColor3 = function(): Color3
				return if afk() then AFK_ON else AFK_OFF
			end
			props.Text = function(): string
				return if afk() then "AFK: Play" else "Sit out"
			end
			props.Visible = showAfk
			props.Activated = function()
				Net.setAfk:fire(not afk())
			end
			return button(props)
		end

		return create("ScreenGui")({
			Name = "Hud",
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Vide.changed("AbsoluteSize", function(size: Vector2)
				canvas(size)
			end),

			-- Everything is drawn at the size that suits the screen (see UiScale). The frame is made bigger by as much as the
			-- scale shrinks it, so after scaling it covers exactly the whole screen.
			create("Frame")({
				Name = "Scaled",
				BackgroundTransparency = 1,
				Size = function(): UDim2
					local grow = 1 / scale()
					return UDim2.fromScale(grow, grow)
				end,
				create("UIScale")({ Scale = scale }),

				-- The column in the middle at the top. What is hidden takes no room in it, and nothing in it can lie over
				-- anything else.
				create("Frame")({
					Name = "Top",
					Position = UDim2.fromOffset(0, TOP),
					Size = UDim2.fromScale(1, 0),
					BackgroundTransparency = 1,
					create("UIListLayout")({
						SortOrder = Enum.SortOrder.LayoutOrder,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0, TOP_GAP),
						Vide.changed("AbsoluteContentSize", function(size: Vector2)
							columnHeight(size.Y)
						end) :: any,
					}),

					panel({
						Name = "Banner",
						LayoutOrder = 1,
						Size = function(): UDim2
							return UDim2.fromOffset(bannerWidth(), BANNER_HEIGHT)
						end,
						Visible = showBanner,
						text({
							Name = "Title",
							Position = UDim2.fromOffset(14, 5),
							Size = UDim2.new(1, -28, 0, 34),
							Comic = true,
							StrokeThickness = 2.5,
							Text = function(): string
								return words().title
							end,
						}),
						text({
							Name = "Subtitle",
							Position = UDim2.fromOffset(14, 40),
							Size = UDim2.new(1, -28, 0, 20),
							StrokeThickness = 1.5,
							Text = function(): string
								return words().subtitle
							end,
						}),
					}),

					-- How many players are still in the fight.
					panel({
						Name = "AliveBadge",
						LayoutOrder = 2,
						Size = UDim2.fromOffset(BADGE_SIZE.X, BADGE_SIZE.Y),
						BackgroundColor3 = Style.RED,
						Radius = 20,
						Visible = function(): boolean
							return Phase.isMatchPhase(phase() :: Phase.Phase) and aliveCount() > 0
						end,
						text({
							Name = "Count",
							Position = UDim2.fromOffset(12, 5),
							Size = UDim2.new(1, -24, 1, -10),
							Comic = true,
							Text = function(): string
								return HudText.alive(aliveCount())
							end,
						}),
					}),

					-- The AFK switch, where the screen is tall enough.
					Vide.switch(short)({
						[false] = function(): Instance
							return afkButton({ LayoutOrder = 3, Size = UDim2.fromOffset(AFK_SIZE.X, AFK_SIZE.Y) })
						end,
					}) :: any,

					-- Switched to AFK for doing nothing.
					panel({
						Name = "AfkNotice",
						LayoutOrder = 4,
						Size = function(): UDim2
							local room = area().X - 2 * (COLUMN_LEFT + BUTTON_SIZE.X + BUTTON_GAP)
							return UDim2.fromOffset(math.min(NOTICE_WIDEST, room), 56)
						end,
						BackgroundColor3 = AFK_ON,
						Visible = function(): boolean
							return afkNotice() and inLobby() and afk() and menu() == ""
						end,
						text({
							Position = UDim2.fromOffset(12, 6),
							Size = UDim2.new(1, -24, 1, -12),
							StrokeThickness = 1.5,
							Text = `You did nothing for {Config.idle.matchesToAfk} matches, so you are AFK now. Tap AFK: Play to join again.`,
						}),
					}),

					-- A reward earned in the lobby.
					panel({
						Name = "LobbyReward",
						LayoutOrder = 5,
						Size = function(): UDim2
							return UDim2.fromOffset(rewardWidth(), 46)
						end,
						BackgroundColor3 = Style.GREEN,
						Radius = 14,
						Visible = function(): boolean
							return lobbyReward() ~= "" and inLobby() and menu() == ""
						end,
						text({
							Position = UDim2.fromOffset(12, 6),
							Size = UDim2.new(1, -24, 1, -12),
							StrokeThickness = 2,
							Text = lobbyReward,
						}),
					}),

					RewardToasts(canShowRewards, rewardWidth, { LayoutOrder = 6 }),
				}),

				-- On a short screen the AFK switch stands beside the banner.
				Vide.switch(short)({
					[true] = function(): Instance
						return afkButton({
							Position = function(): UDim2
								local top = TOP + (BANNER_HEIGHT - SHORT_AFK_SIZE.Y) / 2
								return UDim2.new(0.5, bannerWidth() / 2 + BUTTON_GAP, 0, top)
							end,
							Size = UDim2.fromOffset(SHORT_AFK_SIZE.X, SHORT_AFK_SIZE.Y),
						})
					end,
				}) :: any,

				-- The big words in the middle: 3, 2, 1, GO! and the winner.
				text({
					Name = "Center",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, CENTER_AT),
					Size = UDim2.new(0.8, 0, 0, CENTER_HEIGHT),
					Comic = true,
					StrokeThickness = 6,
					TextColor3 = function(): Color3
						return centerColor(phase() :: Phase.Phase, winnerName(), draw())
					end,
					Text = center,
					Visible = function(): boolean
						return center() ~= ""
					end,
					centerPop,
				}),

				KillFeed(function(): boolean
					return role() ~= Role.Lobby
				end, feedPlace),

				-- The coins, and under them the bonuses that are active now.
				panel({
					Name = "Coins",
					Position = UDim2.fromOffset(COLUMN_LEFT, TOP),
					Size = function(): UDim2
						local bonuses = (if showFriend() then 1 else 0) + (if showBoost() then 1 else 0)
						return UDim2.fromOffset(COINS_WIDTH, 44 + bonuses * BONUS_HEIGHT)
					end,
					Radius = 18,
					Visible = showCoins,
					coinPop,
					Style.coin(30, {
						Name = "Coin",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromOffset(8, 22),
					}),
					text({
						Name = "Amount",
						Position = UDim2.fromOffset(46, 6),
						Size = UDim2.new(1, -56, 0, 32),
						TextXAlignment = Enum.TextXAlignment.Left,
						Comic = true,
						Text = function(): string
							return HudText.number(coins() or 0)
						end,
					}),
					text({
						Name = "FriendBonus",
						Position = UDim2.fromOffset(8, 40),
						Size = UDim2.new(1, -16, 0, BONUS_HEIGHT),
						Text = `+{Config.rewards.friendBonusPercent}% friend bonus`,
						Visible = showFriend,
					}),
					text({
						Name = "Boost",
						Position = function(): UDim2
							return UDim2.fromOffset(8, 40 + (if showFriend() then BONUS_HEIGHT else 0))
						end,
						Size = UDim2.new(1, -16, 0, BONUS_HEIGHT),
						TextColor3 = Style.GOLD,
						Text = function(): string
							return `Boost: {BoostRules.timeLeft(boostLeft())}`
						end,
						Visible = showBoost,
					}),
				}),

				-- (On a short screen it stays below the column at the top, with its reward pop-ups.)
				PayoutPopup(
					function(): boolean
						return role() == Role.Lobby and menu() == ""
					end,
					profile,
					area,
					function(): number
						return if short() then TOP + columnHeight() / scale() + TOP_GAP else TOP
					end,
					function(): number
						return if preferredInput() == Enum.PreferredInput.Touch then THUMB_ROOM / scale() else 0
					end
				),

				-- The three buttons. The Locker and Rewards have a dot when there is something new.
				button({
					Name = "LockerButton",
					Icon = "Locker",
					Selected = function()
						return menu() == "Locker"
					end,
					Position = placeOf("Locker"),
					Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
					BackgroundColor3 = Color3.fromRGB(170, 89, 255),
					Text = "Locker",
					Visible = showMenus,
					Activated = function()
						toggle("Locker")
					end,
					Style.dot({
						Visible = function(): boolean
							local view = profile()
							return view ~= nil and Cosmetics.anyNew(view.locker)
						end,
					}),
				}),
				button({
					Name = "ShopButton",
					Icon = "Shop",
					Selected = function()
						return menu() == "Shop"
					end,
					Position = placeOf("Shop"),
					Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
					BackgroundColor3 = Color3.fromRGB(42, 218, 122),
					Text = "Shop",
					Visible = showMenus,
					Activated = function()
						if menu() == "Shop" then
							menu("")
						else
							openShop(ShopWindow.PICKS)
						end
					end,
				}),
				button({
					Name = "RewardsButton",
					Icon = "Rewards",
					Selected = function(): boolean
						return menu() == "Rewards" or menu() == "Pass" or menu() == "Quests"
					end,
					Position = placeOf("Rewards"),
					Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
					BackgroundColor3 = Color3.fromRGB(255, 182, 30),
					Text = "Rewards",
					Visible = showMenus,
					Activated = function()
						toggle("Rewards")
					end,
					Style.dot({
						Visible = function(): boolean
							return UiNavigation.rewardNews(passNews(), boxWaiting())
						end,
					}),
				}),

				settingsParts.button,
				settingsParts.window,
				ShopWindow.new({
					profile = profile,
					visible = shopOpen,
					tab = shopTab,
					chosen = shopItem,
					area = area,
					onClose = function()
						menu("")
					end,
				}),
				LockerWindow({
					profile = profile,
					visible = function(): boolean
						return menu() == "Locker" and primaryAllowed()
					end,
					area = area,
					onClose = function()
						menu("")
					end,
					-- A Robux exclusive opens Robux; a coin item opens Cosmetics filtered to its category. The shop opens
					-- with the item chosen.
					openShop = function(item: Catalogue.Item)
						openShop(if item.source == "Robux" then ShopWindow.ROBUX else item.category, item.id)
					end,
				}),
				RewardsWindow({
					visible = function(): boolean
						return menu() == "Rewards" and primaryAllowed()
					end,
					area = area,
					passNews = passNews,
					boxWaiting = boxWaiting,
					openPass = function()
						menu("Pass")
					end,
					openQuests = function()
						menu("Quests")
					end,
					onClose = function()
						menu("")
					end,
				}),
				BattlePassWindow({
					profile = profile,
					visible = function(): boolean
						return menu() == "Pass" and primaryAllowed()
					end,
					area = area,
					onClose = function()
						menu("")
					end,
				}),
				QuestsWindow({
					profile = profile,
					visible = function(): boolean
						return menu() == "Quests" and primaryAllowed()
					end,
					area = area,
					onClose = function()
						menu("")
					end,
				}),

				-- The tutorial prompt, for a new player. After a real fight the sign beside the dummy is enough.
				panel({
					Name = "Tutorial",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.74),
					Size = UDim2.fromOffset(460, 86),
					BackgroundColor3 = Style.RED,
					Radius = 16,
					Visible = function(): boolean
						return showTutorial() and not enteredMatch() and not inPark() and menu() == ""
					end,
					text({
						Name = "Title",
						Position = UDim2.fromOffset(12, 6),
						Size = UDim2.new(1, -24, 0, 42),
						Comic = true,
						StrokeThickness = 2.5,
						Text = function(): string
							return `Punch your dummy! ({tutorialHits() or 0}/{Config.lobbyActivities.tutorialHits})`
						end,
					}),
					text({
						Name = "Hint",
						Position = UDim2.fromOffset(12, 52),
						Size = UDim2.new(1, -24, 0, 24),
						StrokeThickness = 1.5,
						Text = function(): string
							return punchHint(preferredInput())
						end,
					}),
				}),

				-- Spectating: who is watched, and the arrows to switch.
				panel({
					Name = "Spectate",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -24),
					Size = UDim2.fromOffset(400, 54),
					Visible = watching,
					button({
						Name = "Previous",
						Position = UDim2.fromOffset(5, 5),
						Size = UDim2.fromOffset(44, 44),
						BackgroundColor3 = AFK_OFF,
						Text = "<",
						Visible = canSwitch,
						Activated = function()
							spectator.previous()
						end,
					}),
					text({
						Name = "Watching",
						Position = UDim2.fromOffset(56, 9),
						Size = UDim2.new(1, -112, 0, 36),
						Text = function(): string
							return `Watching {watchedName()}`
						end,
					}),
					button({
						Name = "Next",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -5, 0, 5),
						Size = UDim2.fromOffset(44, 44),
						BackgroundColor3 = AFK_OFF,
						Text = ">",
						Visible = canSwitch,
						Activated = function()
							spectator.next()
						end,
					}),
				}),

				-- A knocked-out player can go back to the lobby instead of watching.
				button({
					Name = "BackToLobby",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -86),
					Size = UDim2.fromOffset(220, 46),
					BackgroundColor3 = Style.BLUE,
					Text = "Back to lobby",
					Visible = function(): boolean
						return role() == Role.Out
					end,
					Activated = function()
						Net.backToLobby:fire()
					end,
				}),

				-- The player's data could not be loaded.
				create("Frame")({
					Name = "DataFailed",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(0, 0, 0),
					BackgroundTransparency = 0.35,
					ZIndex = 10,
					Visible = function(): boolean
						return leavingIn() > 0
					end,
					panel({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(480, 150),
						Radius = 16,
						text({
							Position = UDim2.fromOffset(16, 14),
							Size = UDim2.new(1, -32, 0, 44),
							Comic = true,
							Text = "Your data could not be loaded",
						}),
						text({
							Position = UDim2.fromOffset(16, 70),
							Size = UDim2.new(1, -32, 0, 56),
							StrokeThickness = 1.5,
							Text = function(): string
								return `To keep your progress safe, you leave the game in {leavingIn()} seconds. Please rejoin in a moment.`
							end,
						}),
					}),
				}),
			}),
		}) :: ScreenGui
	end, playerGui)
end

return Hud
