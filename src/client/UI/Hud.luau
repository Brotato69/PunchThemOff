--!strict

-- What the player sees on screen in the lobby and during a match, in the comic-book style: the banner at the top (the
-- countdown, how many players are ready, and how a knocked-off player went out), the "players left" badge during a
-- fight, the big 3-2-1, "GO!" and winner in the middle (each pops in), the knock-off feed on the right, the coin counter
-- at the top left (with a "+" that opens the shop's Robux tab, the coin boost's time left beside it and the friend bonus
-- under it), the column of buttons on the left (Locker, Shop, Battle Pass,
-- Quests, AFK and Settings; a dot shows when something is new, affordable or waiting to be opened) and their windows,
-- the tutorial prompt, the message about a reward earned in the lobby, the payout pop-up and the reward pop-ups after a
-- match, the spectating bar with the Back to lobby button, and the messages about AFK and lost data. It only shows the
-- state it is given and never changes the game: its buttons ask the server.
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
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)
local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Settings = require(script.Parent.Parent.Settings)
local Spectator = require(script.Parent.Parent.Spectate.Spectator)
local Sync = require(script.Parent.Parent.Sync)
local BattlePassWindow = require(script.Parent.BattlePassWindow)
local Clock = require(script.Parent.Clock)
local KillFeed = require(script.Parent.KillFeed)
local LockerWindow = require(script.Parent.LockerWindow)
local OfferArt = require(script.Parent.OfferArt)
local PayoutPopup = require(script.Parent.PayoutPopup)
local QuestsWindow = require(script.Parent.QuestsWindow)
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
-- Where the top of the "players left" badge is: just below the banner while the banner shows, else at the top.
local BANNER_TOP = 6
local BANNER_HEIGHT = 66
local BADGE_GAP = 8
-- The coin counter's width (the friend bonus under it is as wide), and the coin boost's badge beside it. The counter
-- pops up a little when coins come in.
local COUNTER_WIDTH = 196
local BOOST_BADGE_WIDTH = 132
local COIN_POP_SCALE = 1.25
local COIN_POP_SECONDS = 0.3
-- The buttons on the left stand in a column, in this order, in the middle of the screen's height but never higher than
-- just below the coin counter and the friend bonus.
local COLUMN = { "Locker", "Shop", "Pass", "Quests", "Afk", "Settings" }
local BUTTON_SIZE = Style.MENU_SIZE
local BUTTON_GAP = 10
local COLUMN_LEFT = 12
local COLUMN_HIGHEST = 96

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

		-- Where each button of the column on the left goes.
		local columnTop = derive(function(): number
			local height = #COLUMN * BUTTON_SIZE.Y + (#COLUMN - 1) * BUTTON_GAP
			return math.max(COLUMN_HIGHEST, math.floor((area().Y - height) / 2))
		end)
		local function placeOf(name: string): () -> UDim2
			local index = table.find(COLUMN, name) :: number
			return function(): UDim2
				if UserInputService.TouchEnabled and area().Y < 570 then
					return UDim2.fromOffset(
						COLUMN_LEFT + math.floor((index - 1) / 3) * (BUTTON_SIZE.X + BUTTON_GAP),
						COLUMN_HIGHEST + ((index - 1) % 3) * (BUTTON_SIZE.Y + BUTTON_GAP)
					)
				end
				return UDim2.fromOffset(COLUMN_LEFT, columnTop() + (index - 1) * (BUTTON_SIZE.Y + BUTTON_GAP))
			end
		end

		-- The menus (Settings, Shop, Locker, Battle Pass and Quests): one window is open at a time ("" for none).
		local menu = source("")
		local function toggle(name: string)
			menu(if menu() == name then "" else name)
		end
		-- The Shop, the Locker, the Battle Pass and the Quests open only in the lobby (also while a match runs without
		-- the player), once their data is there. Their windows close when the player's match starts; Settings stays.
		local canShop = derive(function(): boolean
			local now = role()
			return profile() ~= nil and (now == Role.Lobby or now == Role.Sidelined)
		end)
		Vide.effect(function()
			if not canShop() then
				local open = Vide.untrack(menu)
				if open ~= "" and open ~= "Settings" then
					menu("")
				end
			end
		end)
		-- A controller's selection that stays on a menu's button makes A press that button instead of jumping, so it is let
		-- go when the player's match starts (Settings, which may stay open, keeps it).
		Vide.effect(function()
			if role() ~= Role.Fighting or Vide.untrack(menu) == "Settings" then
				return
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
		-- On a touch screen, Roblox's stick and jump button (and the punch button, which follows them) make room while one
		-- of those windows is open: they would lie over its right side.
		local windowOpen = derive(function(): boolean
			return canShop() and menu() ~= ""
		end)
		Vide.effect(function()
			GuiService.TouchControlsEnabled = not windowOpen()
			playerGui:SetAttribute("MenuVisible", menu() ~= "")
		end)
		Vide.cleanup(function()
			GuiService.TouchControlsEnabled = true
		end)
		-- On a narrow screen the open shop needs the room of the buttons and counters on the left, which then hide.
		local shopOpen = derive(function(): boolean
			return menu() == "Shop" and canShop()
		end)
		local leftShows = derive(function(): boolean
			if UserInputService.TouchEnabled and area().Y < 570 and menu() ~= "" then
				return false
			end
			if shopOpen() then
				return not ShopLayout.of(area()).covers
					and area().X >= ShopLayout.LARGEST.X + 2 * (COLUMN_LEFT + BUTTON_SIZE.X + 14)
			end
			return menu() == "" or area().X >= 780 + 2 * (COLUMN_LEFT + BUTTON_SIZE.X + 14)
		end)
		local showMenus = derive(function(): boolean
			return canShop() and leftShows()
		end)
		local settingsParts = SettingsWindow(settings, menu, placeOf("Settings"), leftShows)
		-- The Battle Pass button's dot: the player reached a tier they have not looked at yet.
		local passNews = derive(function(): boolean
			local view = profile()
			if view == nil then
				return false
			end
			local season = Seasons.numberAt(Workspace:GetServerTimeNow())
			return BattlePass.hasNew(BattlePass.current(view.pass, season))
		end)
		-- The Quests button's dot: a weekly box waiting to be opened.
		local boxWaiting = derive(function(): boolean
			local view = profile()
			return view ~= nil and view.quests.boxes > 0
		end)
		-- The shop's open tab: "Picks" (this week's picks), "Robux" or a category; and the item it shows ("" for none).
		local shopTab = source(ShopWindow.PICKS)
		local shopItem = source("")
		local function openShop(tab: string, itemId: string?)
			if canShop() then
				shopTab(tab)
				shopItem(itemId or "")
				menu("Shop")
			end
		end

		WeeklyShowcase(function(): boolean
			return canShop() and menu() == ""
		end, function(id: string)
			openShop(ShopWindow.PICKS, id)
		end)
		-- The coins counter, and whether a friend is in the server (the friend bonus).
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
		local inPark = source(localPlayer:GetAttribute(ParkRules.PLAYING_ATTRIBUTE) ~= nil)
		Vide.cleanup(localPlayer:GetAttributeChangedSignal(ParkRules.PLAYING_ATTRIBUTE):Connect(function()
			inPark(localPlayer:GetAttribute(ParkRules.PLAYING_ATTRIBUTE) ~= nil)
		end))
		local hasFriend = source(localPlayer:GetAttribute(FriendBonus.ATTRIBUTE) == true)
		Vide.cleanup(localPlayer:GetAttributeChangedSignal(FriendBonus.ATTRIBUTE):Connect(function()
			hasFriend(localPlayer:GetAttribute(FriendBonus.ATTRIBUTE) == true)
		end))
		-- The counter stays out of the way during the player's own fight.
		local showCoins = derive(function(): boolean
			return coins() ~= nil and role() ~= Role.Fighting and leftShows()
		end)
		-- How long the player's coin boost still runs, counted on the server's clock while its badge shows.
		local boostEndsAt = derive(function(): number
			local view = profile()
			return if view ~= nil then view.boostEndsAt else 0
		end)
		local boostClock = Clock.ticking(function(): boolean
			return showCoins() and boostEndsAt() > 0
		end)
		local boostLeft = derive(function(): number
			local ends = boostEndsAt()
			return if ends > 0 then math.max(0, ends - boostClock()) else 0
		end)

		-- The reward pop-ups show in the lobby when no window is open and nothing big is in the middle of the screen.
		local canShowRewards = derive(function(): boolean
			return canShop() and menu() == "" and center() == ""
		end)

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

				-- The banner at the top.
				panel({
					Name = "Banner",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, BANNER_TOP),
					Size = UDim2.fromOffset(440, BANNER_HEIGHT),
					Visible = function(): boolean
						return words().title ~= "" and (not inPark() or phase() ~= Phase.Waiting)
					end,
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
					AnchorPoint = Vector2.new(0.5, 0),
					Position = function(): UDim2
						local top = if words().title ~= "" then BANNER_TOP + BANNER_HEIGHT + BADGE_GAP else BANNER_TOP
						return UDim2.new(0.5, 0, 0, top)
					end,
					Size = UDim2.fromOffset(210, 40),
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

				-- The big words in the middle: 3, 2, 1, GO! and the winner.
				text({
					Name = "Center",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.3),
					Size = UDim2.new(0.8, 0, 0, 120),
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

				KillFeed(),

				-- The coin counter, at the top left, with a "+" that opens the shop's Robux tab (only where the shop opens).
				panel({
					Name = "Coins",
					Position = UDim2.fromOffset(12, 6),
					Size = UDim2.fromOffset(COUNTER_WIDTH, 44),
					Radius = 22,
					Visible = showCoins,
					coinPop,
					Style.coin(30, {
						Name = "Coin",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, 8, 0.5, 0),
					}),
					text({
						Name = "Amount",
						Position = UDim2.fromOffset(46, 6),
						Size = UDim2.new(1, -94, 1, -12),
						TextXAlignment = Enum.TextXAlignment.Left,
						Comic = true,
						Text = function(): string
							return HudText.number(coins() or 0)
						end,
					}),
					Style.plus(34, {
						Name = "GetCoins",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -5, 0.5, 0),
						Visible = canShop,
						Activated = function()
							openShop(ShopWindow.ROBUX)
						end,
					}),
				}),

				-- The coin boost, beside the coin counter while it runs: its badge and the time left. Pressing it opens the
				-- shop's Robux tab.
				panel({
					Name = "Boost",
					Position = UDim2.fromOffset(12 + COUNTER_WIDTH + 8, 6),
					Size = UDim2.fromOffset(BOOST_BADGE_WIDTH, 44),
					BackgroundColor3 = Style.ORANGE:Lerp(Style.PANEL, 0.45),
					Radius = 22,
					Visible = function(): boolean
						return showCoins() and boostLeft() > 0
					end,
					create("Frame")({
						Name = "Badge",
						Position = UDim2.fromOffset(4, 3),
						Size = UDim2.fromOffset(38, 38),
						BackgroundTransparency = 1,
						OfferArt.boost(38),
					}),
					text({
						Name = "TimeLeft",
						Position = UDim2.fromOffset(48, 8),
						Size = UDim2.new(1, -58, 1, -16),
						Comic = true,
						Text = function(): string
							return BoostRules.timeLeft(boostLeft())
						end,
					}),
					create("TextButton")({
						Name = "Open",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Text = "",
						Activated = function()
							openShop(ShopWindow.ROBUX)
						end,
					}),
				}),

				-- The friend bonus, under the coin counter, while a friend is in the server.
				panel({
					Name = "FriendBonus",
					Position = UDim2.fromOffset(12, 56),
					Size = UDim2.fromOffset(COUNTER_WIDTH, 30),
					BackgroundColor3 = Style.GREEN,
					Radius = 15,
					EdgeThickness = 2,
					Visible = function(): boolean
						return showCoins() and hasFriend()
					end,
					text({
						Position = UDim2.fromOffset(8, 4),
						Size = UDim2.new(1, -16, 1, -8),
						StrokeThickness = 1.5,
						Text = `+{Config.rewards.friendBonusPercent}% friend bonus`,
					}),
				}),

				PayoutPopup(function(): Role.Role
					return role() :: Role.Role
				end, profile),
				RewardToasts(canShowRewards),

				-- The AFK switch. A fighter in the running match does not need it.
				button({
					Name = "AfkButton",
					Icon = "Afk",
					Selected = function()
						return afk()
					end,
					Position = placeOf("Afk"),
					Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
					BackgroundColor3 = function(): Color3
						return if afk() then AFK_ON else AFK_OFF
					end,
					Text = function(): string
						return if afk() then "AFK: ON" else "AFK: OFF"
					end,
					Visible = function(): boolean
						return role() ~= Role.Fighting and leftShows()
					end,
					Activated = function()
						Net.setAfk:fire(not afk())
					end,
				}),

				-- The Locker, the Shop, the Battle Pass and the Quests, above the AFK switch.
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
					Style.dot({
						Visible = function(): boolean
							local view = profile()
							return view ~= nil and Cosmetics.canAffordSomething(view)
						end,
					}),
				}),
				button({
					Name = "PassButton",
					Icon = "Pass",
					Selected = function()
						return menu() == "Pass"
					end,
					Position = placeOf("Pass"),
					Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
					BackgroundColor3 = Color3.fromRGB(255, 182, 30),
					Text = "Pass",
					Visible = showMenus,
					Activated = function()
						toggle("Pass")
					end,
					Style.dot({ Visible = passNews }),
				}),
				button({
					Name = "QuestsButton",
					Icon = "Quests",
					Selected = function()
						return menu() == "Quests"
					end,
					Position = placeOf("Quests"),
					Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y),
					BackgroundColor3 = Color3.fromRGB(22, 209, 204),
					Text = "Quests",
					Visible = showMenus,
					Activated = function()
						toggle("Quests")
					end,
					Style.dot({ Visible = boxWaiting }),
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
						return menu() == "Locker" and canShop()
					end,
					area = area,
					onClose = function()
						menu("")
					end,
					-- A Robux exclusive is on the Robux tab, anything else sold in the shop on its category's tab. The shop opens
					-- with the item chosen.
					openShop = function(item: Catalogue.Item)
						openShop(if item.source == "Robux" then ShopWindow.ROBUX else item.category, item.id)
					end,
				}),
				BattlePassWindow({
					profile = profile,
					visible = function(): boolean
						return menu() == "Pass" and canShop()
					end,
					area = area,
					onClose = function()
						menu("")
					end,
				}),
				QuestsWindow({
					profile = profile,
					visible = function(): boolean
						return menu() == "Quests" and canShop()
					end,
					area = area,
					onClose = function()
						menu("")
					end,
				}),

				-- The tutorial prompt.
				panel({
					Name = "Tutorial",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.74),
					Size = UDim2.fromOffset(460, 86),
					BackgroundColor3 = Style.RED,
					Radius = 16,
					-- (Not during a round of Punch-a-Pop: there are other things to punch then.)
					Visible = function(): boolean
						return showTutorial() and not inPark()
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

				-- A reward earned in the lobby. It stands below the message about being AFK.
				panel({
					Name = "LobbyReward",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = function(): UDim2
						return UDim2.new(0.5, 0, 0, if afkNotice() then 196 else 142)
					end,
					Size = UDim2.fromOffset(380, 46),
					BackgroundColor3 = Style.GREEN,
					Radius = 14,
					Visible = function(): boolean
						return lobbyReward() ~= "" and inLobby()
					end,
					text({
						Position = UDim2.fromOffset(12, 6),
						Size = UDim2.new(1, -24, 1, -12),
						StrokeThickness = 2,
						Text = lobbyReward,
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

				-- Switched to AFK for doing nothing. It stands below the "players left" badge.
				panel({
					Name = "AfkNotice",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 132),
					Size = UDim2.fromOffset(520, 56),
					BackgroundColor3 = AFK_ON,
					Visible = afkNotice,
					text({
						Position = UDim2.fromOffset(12, 6),
						Size = UDim2.new(1, -24, 1, -12),
						StrokeThickness = 1.5,
						Text = `You did nothing for {Config.idle.matchesToAfk} matches, so you are AFK now. Tap AFK to play again.`,
					}),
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
