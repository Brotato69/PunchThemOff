--!strict

-- What the game tells Roblox's analytics (through Analytics): the coins and XP that matches, quests, the Battle Pass,
-- boxes and the lobby pay, the coins bought with Robux (Roblox counts the Robux itself), the coins spent in the shop,
-- every visit's journey from joining to the second match (a funnel) and how long its steps take, the tutorial, the
-- rounds of Punch-a-Pop and the dummies knocked off in the lobby, every fighter's match (in it, took part, still there
-- at the end), the Battle Pass tiers players reach (a funnel per season), how long fights last, punches thrown and
-- missed, glove clashes (see PunchTally), knock-offs, players leaving a match early, how many matches players play in a
-- row, weekly quest sets finished, what boxes hold, how often the referee put a player right, and which parts of the shop
-- players look at. It only listens, and never changes the game.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local Boxes = require(ReplicatedStorage.Shared.Game.Boxes)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Net = require(ReplicatedStorage.Shared.Net)
local Payout = require(ReplicatedStorage.Shared.Game.Payout)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Quests = require(ReplicatedStorage.Shared.Game.Quests)
local RateLimiter = require(ReplicatedStorage.Shared.Game.RateLimiter)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local UiNavigation = require(ReplicatedStorage.Shared.Game.UiNavigation)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local Fighters = require(script.Parent.Parent.Match.Fighters)
local MatchListener = require(script.Parent.Parent.Match.MatchListener)
local PayoutService = require(script.Parent.Parent.Match.PayoutService)
local Analytics = require(script.Parent.Analytics)
local PunchTally = require(script.Parent.PunchTally)

type State = MatchMachine.State

export type GameAnalytics = MatchListener.Listener & {
	-- A player knocked off the tutorial's dummy, which paid them its coins.
	tutorialDone: (player: Player) -> (),
	-- A player stands in the lobby with their data loaded: from now on they can play. Only the first time in a visit
	-- counts.
	ready: (player: Player) -> (),
	-- A player threw a punch, and a punch of theirs hit something (anywhere, also in the lobby). Only the first of each
	-- in a visit counts, for how long it took.
	firstPunch: (player: Player) -> (),
	firstHit: (userId: number) -> (),
	-- How many of a fighter's punches hit someone in the running (or just finished) match.
	hitCount: (userId: number) -> number,
	-- A player's round of Punch-a-Pop started, and ended with this score ("Time", "Match" or "Left").
	popStarted: (player: Player) -> (),
	popRound: (player: Player, score: number, reason: string) -> (),
	-- A hopping dummy paid coins, for this (its name in the economy view); `balance` is the player's coins after it.
	lobbyPaid: (player: Player, kind: string, coins: number, balance: number) -> (),
	-- A hopping dummy was knocked off: `rare` for the golden one, `last` for the player who hit it last.
	dummyDefeat: (player: Player, rare: boolean, last: boolean) -> (),
	-- A player threw a punch, a punch of theirs hit another fighter, and their glove clashed with others (these ids).
	-- Only punches in the fight count. A clash earns nothing: it is only counted here, and is no miss.
	thrown: (userId: number) -> (),
	landed: (userId: number) -> (),
	clashed: (userIds: { number }) -> (),
	-- The referee put a player right (see RefereeService), and why: it should only ever happen to cheaters, and this
	-- shows whether it does.
	putRight: (player: Player, reason: string) -> (),
	-- A fighter was paid for a match (see PayoutService).
	paid: (player: Player, report: PayoutService.Report) -> (),
	-- A round of Punch-a-Pop paid coins; `balance` is the player's coins after it.
	parkPaid: (player: Player, coins: number, balance: number) -> (),
	-- A player bought an item (its id) in the coin shop; `balance` is their coins after it.
	bought: (player: Player, itemId: string, price: number, balance: number) -> (),
	-- A player opened a box; `balance` is their coins after it.
	boxOpened: (player: Player, opened: Boxes.Opened, balance: number) -> (),
	-- A Robux purchase of a developer product was paid (see PlayerProfile.payReceipt).
	purchased: (player: Player, paid: PlayerProfile.Paid) -> (),
	stop: () -> (),
}

-- Which coins of a payout count as what, for the analytics' economy view.
local COIN_SOURCES: { { kinds: { Payout.LineKind }, sku: string, kind: Enum.AnalyticsEconomyTransactionType } } = {
	{
		kinds = { "TakingPart", "Alive", "KnockOffs", "Place", "Draw" },
		sku = "MatchPayout",
		kind = Enum.AnalyticsEconomyTransactionType.Gameplay,
	},
	{ kinds = { "Boost" }, sku = "CoinBoost", kind = Enum.AnalyticsEconomyTransactionType.Gameplay },
	{ kinds = { "FirstMatch" }, sku = "FirstMatch", kind = Enum.AnalyticsEconomyTransactionType.Onboarding },
	{ kinds = { "FirstOfDay" }, sku = "FirstMatchOfDay", kind = Enum.AnalyticsEconomyTransactionType.TimedReward },
	{ kinds = { "Friend" }, sku = "FriendBonus", kind = Enum.AnalyticsEconomyTransactionType.Gameplay },
}

-- What the analytics call the coins a Battle Pass reward gave.
local function passSku(reward: BattlePass.Given): string
	if reward.item ~= nil then
		return "PassDuplicate"
	end
	return if reward.track == "Premium" then "PassPremium" else "PassFree"
end

-- The coins Battle Pass rewards gave together.
local function passCoins(given: { BattlePass.Given }): number
	local coins = 0
	for _, reward in given do
		coins += reward.coins
	end
	return coins
end

-- Tells the analytics about the coins of Battle Pass rewards, one after another, from the balance before them. Returns
-- the balance after them.
local function logPassCoins(player: Player, given: { BattlePass.Given }, balance: number): number
	for _, reward in given do
		if reward.coins > 0 then
			balance += reward.coins
			Analytics.earned(
				player,
				"Coins",
				reward.coins,
				balance,
				Enum.AnalyticsEconomyTransactionType.Gameplay,
				passSku(reward)
			)
		end
	end
	return balance
end

-- One visit of a player to this server.
type Session = {
	id: string,
	joinedAt: number,
	-- When they could play for the first time (nil: not yet).
	readyAt: number?,
	-- Whether they threw a punch, hit something and bought something in the shop.
	punched: boolean,
	hit: boolean,
	purchased: boolean,
	-- What their screen said about the shop, each once, and how many that are.
	shopSignals: { [string]: boolean },
	shopSignalCount: number,
	-- How many fights they were in at "GO!", how many of those they saw end, and the match they are in now.
	fights: number,
	finished: number,
	current: string?,
	-- When they were knocked out of their latest fight (nil once the next one starts).
	outAt: number?,
}

local GameAnalytics = {}

function GameAnalytics.start(data: PlayerDataApi.PlayerData, fighters: Fighters.Fighters): GameAnalytics
	local trove = Trove.new()
	local shopLimiter = RateLimiter.new({ shopUi = Config.shop.uiSignalLimit })
	local latest = MatchMachine.new()
	-- The running match: its funnel id, when its fight started (os.clock()), and every fighter's punches in it.
	local matchId = ""
	local fightStartedAt: number? = nil
	local punches = PunchTally.new()
	-- How many matches in a row each player in the server has been in.
	local streaks: { [number]: number } = {}

	local function matchesPlayed(player: Player): number?
		local getter = data.viewGetter(player)
		return if getter ~= nil then getter().matchesPlayed else nil
	end

	local function endStreak(player: Player)
		local streak = streaks[player.UserId]
		streaks[player.UserId] = nil
		if streak ~= nil and streak > 0 then
			Analytics.custom(player, "MatchesInARow", streak)
		end
	end

	local sessions: { [number]: Session } = {}
	-- How many of each fighter's punches hit someone in this match.
	local successfulHits: { [number]: number } = {}

	-- A visit starts before the player's data has loaded, so leaving while it loads shows too.
	local function joined(player: Player)
		if sessions[player.UserId] ~= nil then
			return
		end
		local session: Session = {
			id = HttpService:GenerateGUID(false),
			joinedAt = os.clock(),
			readyAt = nil,
			punched = false,
			hit = false,
			fights = 0,
			finished = 0,
			current = nil,
			outAt = nil,
			purchased = false,
			shopSignals = {},
			shopSignalCount = 0,
		}
		sessions[player.UserId] = session
		Analytics.journeyStep(player, session.id, Analytics.JourneyStep.Joined)
		Analytics.custom(player, "PopulationAtJoin", #Players:GetPlayers())
	end
	trove:Connect(Players.PlayerAdded, joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		endStreak(player)
		shopLimiter.forget(player.UserId)
		local session = sessions[player.UserId]
		sessions[player.UserId] = nil
		if session ~= nil then
			local status = if session.readyAt == nil
				then "Loading"
				elseif session.fights == 0 then "BeforeFirstFight"
				elseif session.outAt ~= nil then "Eliminated"
				else "AfterFightStart"
			Analytics.custom(
				player,
				"SessionExitSeconds",
				math.floor(os.clock() - session.joinedAt),
				{ "Stage - " .. status }
			)
			Analytics.custom(player, "FightsPerSession", session.fights)
		end
	end)

	-- What a player looked at in the shop, as their screen says. A changed game could send anything, so only what the shop
	-- really has counts, each once per visit and not more than so many. What was sold comes from the server's own shop
	-- (see the coins spent, below), never from this.
	trove:Add(Net.shopUi:connect(function(player: Player, event: string, value: string)
		local session = sessions[player.UserId]
		if
			session == nil
			or not shopLimiter.allow(player.UserId, "shopUi", os.clock())
			or not data.isReady(player)
			or not UiNavigation.validShopEvent(event, value)
		then
			return
		end
		local key = `{event}:{value}`
		if session.shopSignals[key] or session.shopSignalCount >= Config.shop.uiSignalsPerVisit then
			return
		end
		session.shopSignals[key] = true
		session.shopSignalCount += 1
		local fields: { string } = {}
		if event == "ShopSectionViewed" then
			table.insert(fields, `Section - {value}`)
		elseif event == "ShopItemPreviewed" then
			local item = Catalogue.item(value)
			if item ~= nil then
				table.insert(fields, `Category - {item.category}`)
			end
		end
		Safely.run("Analytics", function()
			Analytics.custom(player, event, 1, fields)
		end)
	end))

	local function matchStarted()
		matchId = HttpService:GenerateGUID(false)
		fightStartedAt = nil
		punches.clear()
		table.clear(successfulHits)
	end

	-- "GO!": only now does a match count as played, for the fighters who are still in it.
	local function fightBegan(state: State)
		fightStartedAt = os.clock()
		for _, player in Players:GetPlayers() do
			local userId = player.UserId
			if table.find(state.alive, userId) == nil then
				-- In the server but not in this match (AFK, or just arrived): their run of matches is over.
				endStreak(player)
				continue
			end
			streaks[userId] = (streaks[userId] or 0) + 1
			Analytics.matchStep(player, matchId, Analytics.MatchStep.Started)
			local session = sessions[userId]
			if session == nil then
				continue
			end
			session.fights += 1
			session.current = matchId
			if session.outAt ~= nil then
				Analytics.custom(player, "EliminationToNextFight", math.floor(os.clock() - session.outAt))
				session.outAt = nil
			end
			if session.fights == 1 then
				Analytics.journeyStep(player, session.id, Analytics.JourneyStep.FirstFight)
				Analytics.custom(player, "TimeToFirstFight", math.floor(os.clock() - session.joinedAt))
			elseif session.fights == 2 and session.finished >= 1 then
				Analytics.journeyStep(player, session.id, Analytics.JourneyStep.SecondFight)
			end
		end
	end

	-- How long the fight lasted, once per match (sent for one player who is still in the server).
	local function matchEnded(state: State)
		local startedAt = fightStartedAt
		if startedAt == nil then
			return
		end
		local endedAt = startedAt
		for _, removal in state.removed do
			endedAt = math.max(endedAt, removal.at)
		end
		local result = if state.winner ~= nil then "Win" elseif #state.drawn > 0 then "Draw" else "NoWinner"
		for _, userId in state.fighters do
			local player = Players:GetPlayerByUserId(userId)
			if player ~= nil and not fighters.isTestFighter(userId) then
				Analytics.custom(
					player,
					"MatchLength",
					math.floor(endedAt - startedAt),
					{ `Players - {#state.fighters}`, `Result - {result}` }
				)
				return
			end
		end
	end

	local function onStateChanged(state: State, previous: State)
		latest = state
		-- Who was knocked out just now: how long until their next fight is counted from here.
		if state.phase ~= Phase.Intro and state.phase ~= Phase.Waiting then
			for index = #previous.removed + 1, #state.removed do
				local removed = state.removed[index]
				local session = sessions[removed.userId]
				if session ~= nil and removed.reason == "Eliminated" then
					session.outAt = os.clock()
				end
			end
		end
		if state.phase == previous.phase then
			return
		end
		if state.phase == Phase.Intro then
			matchStarted()
		elseif state.phase == Phase.Fight then
			fightBegan(state)
		elseif state.phase == Phase.Winner then
			matchEnded(state)
		end
	end

	local function inFight(userId: number): boolean
		return latest.phase == Phase.Fight and table.find(latest.alive, userId) ~= nil
	end

	local function paid(player: Player, report: PayoutService.Report)
		local userId = player.UserId
		local payout = report.payout
		local gains = report.totals.gains
		-- Each part of the coins on its own, each with the balance right after it, as if paid one after another: the
		-- match, then its quests, then the Battle Pass rewards.
		local balance = report.totals.coins - payout.coins - gains.questCoins - passCoins(gains.passRewards)
		for _, source in COIN_SOURCES do
			local amount = 0
			for _, line in payout.lines do
				if table.find(source.kinds, line.kind) ~= nil then
					amount += line.coins
				end
			end
			if amount > 0 then
				balance += amount
				Analytics.earned(player, "Coins", amount, balance, source.kind, source.sku)
			end
		end
		for _, id in gains.quests do
			local quest = Quests.find(id)
			if quest ~= nil then
				balance += quest.coins
				Analytics.earned(
					player,
					"Coins",
					quest.coins,
					balance,
					Enum.AnalyticsEconomyTransactionType.Gameplay,
					id
				)
			end
		end
		logPassCoins(player, gains.passRewards, balance)

		local xp = report.totals.xp - gains.questXp
		Analytics.earned(player, "XP", payout.xp, xp, Enum.AnalyticsEconomyTransactionType.Gameplay, "MatchPayout")
		for _, id in gains.quests do
			local quest = Quests.find(id)
			if quest ~= nil then
				xp += quest.xp
				Analytics.earned(player, "XP", quest.xp, xp, Enum.AnalyticsEconomyTransactionType.Gameplay, id)
			end
		end
		if gains.setDone then
			Analytics.custom(player, "WeeklyQuestsDone", 1)
		end
		for tier = gains.tierBefore + 1, gains.tier do
			Analytics.passTier(player, gains.season, tier)
		end

		if report.tookPart then
			Analytics.matchStep(player, matchId, Analytics.MatchStep.TookPart)
			if report.stayed then
				Analytics.matchStep(player, matchId, Analytics.MatchStep.Finished)
			end
		end
		local session = sessions[userId]
		if report.stayed and session ~= nil and session.current == matchId then
			session.finished += 1
			session.current = nil
			if session.fights == 1 then
				Analytics.journeyStep(player, session.id, Analytics.JourneyStep.FirstMatchEnded)
			elseif session.fights == 2 and session.finished == 2 then
				Analytics.journeyStep(player, session.id, Analytics.JourneyStep.SecondMatchEnded)
			end
		end

		local tally = punches.totals(userId)
		Analytics.custom(player, "PunchesThrown", tally.thrown)
		Analytics.custom(player, "PunchesMissed", tally.missed)
		Analytics.custom(player, "GloveClashes", tally.clashes)
		Analytics.custom(player, "KnockOffs", report.knockOffs)
		if not report.stayed then
			local while_ = if report.leftWhileAlive then "Alive" else "Out"
			Analytics.custom(player, "LeftMatch", math.floor(report.leftAfterSeconds), { `While - {while_}` })
		end
	end

	return {
		onStateChanged = onStateChanged,
		tutorialDone = function(player: Player)
			Analytics.custom(player, "TutorialThreeHits", 1)
			local getter = data.viewGetter(player)
			if getter ~= nil then
				Analytics.earned(
					player,
					"Coins",
					Config.lobbyActivities.tutorialCoins,
					getter().coins,
					Enum.AnalyticsEconomyTransactionType.Onboarding,
					"TutorialThreeHits"
				)
			end
		end,
		ready = function(player: Player)
			local session = sessions[player.UserId]
			if session == nil or session.readyAt ~= nil then
				return
			end
			local now = os.clock()
			session.readyAt = now
			Analytics.journeyStep(player, session.id, Analytics.JourneyStep.Playable)
			local previous = matchesPlayed(player)
			Analytics.custom(
				player,
				"TimeToPlayable",
				math.floor(now - session.joinedAt),
				{ if previous == 0 then "Cohort - NoPriorMatches" else "Cohort - Returning" }
			)
		end,
		firstPunch = function(player: Player)
			local session = sessions[player.UserId]
			if session ~= nil and not session.punched and session.readyAt ~= nil then
				session.punched = true
				Analytics.custom(player, "TimeToFirstPunch", math.floor(os.clock() - session.readyAt))
			end
		end,
		firstHit = function(userId: number)
			local session = sessions[userId]
			local player = Players:GetPlayerByUserId(userId)
			if session ~= nil and player ~= nil and not session.hit and session.readyAt ~= nil then
				session.hit = true
				Analytics.custom(player, "TimeToFirstHit", math.floor(os.clock() - session.readyAt))
			end
		end,
		hitCount = function(userId: number): number
			return successfulHits[userId] or 0
		end,
		popStarted = function(player: Player)
			Analytics.custom(player, "PopRoundStarted", 1)
		end,
		popRound = function(player: Player, score: number, reason: string)
			Analytics.custom(player, "PopRoundScore", score, { "End - " .. reason })
		end,
		lobbyPaid = function(player: Player, kind: string, coins: number, balance: number)
			Analytics.earned(player, "Coins", coins, balance, Enum.AnalyticsEconomyTransactionType.Gameplay, kind)
		end,
		dummyDefeat = function(player: Player, rare: boolean, last: boolean)
			Analytics.custom(player, "LobbyDummyDefeat", 1, {
				if rare then "Dummy - Golden" else "Dummy - Normal",
				if last then "Credit - Finisher" else "Credit - Assist",
			})
		end,
		thrown = function(userId: number)
			if inFight(userId) then
				punches.thrown(userId)
			end
		end,
		landed = function(userId: number)
			if inFight(userId) then
				punches.landed(userId)
				successfulHits[userId] = (successfulHits[userId] or 0) + 1
			end
		end,
		clashed = function(userIds: { number })
			for _, userId in userIds do
				if inFight(userId) then
					punches.clashed(userId)
				end
			end
		end,
		putRight = function(player: Player, reason: string)
			Safely.run("Analytics", function()
				Analytics.custom(player, "PutRight", 1, { `Reason - {reason}` })
			end)
		end,
		paid = function(player: Player, report: PayoutService.Report)
			-- The analytics must never get in the way of the payout itself.
			Safely.run("Analytics", function()
				paid(player, report)
			end)
		end,
		parkPaid = function(player: Player, coins: number, balance: number)
			Analytics.earned(
				player,
				"Coins",
				coins,
				balance,
				Enum.AnalyticsEconomyTransactionType.Gameplay,
				"PunchPark"
			)
		end,
		bought = function(player: Player, itemId: string, price: number, balance: number)
			Analytics.spent(player, "Coins", price, balance, Enum.AnalyticsEconomyTransactionType.Shop, itemId)
			local session = sessions[player.UserId]
			if session ~= nil and not session.purchased then
				session.purchased = true
				Analytics.custom(player, "TimeToFirstSessionCosmetic", math.floor(os.clock() - session.joinedAt))
			end
		end,
		boxOpened = function(player: Player, opened: Boxes.Opened, balance: number)
			local item = Catalogue.item(opened.item)
			local rarity = if item ~= nil then item.rarity else "Unknown"
			local duplicate = if opened.coins > 0 then "Yes" else "No"
			Analytics.custom(player, "BoxOpened", 1, { `Rarity - {rarity}`, `Duplicate - {duplicate}` })
			Analytics.earned(
				player,
				"Coins",
				opened.coins,
				balance,
				Enum.AnalyticsEconomyTransactionType.Gameplay,
				"BoxDuplicate"
			)
		end,
		purchased = function(player: Player, purchase: PlayerProfile.Paid)
			-- The premium pass's rewards first (as a match's are), then the coins bought. Roblox's own purchase
			-- analytics already count the Robux and the boosts.
			local before = purchase.balance - purchase.coins - passCoins(purchase.premiumRewards)
			local balance = logPassCoins(player, purchase.premiumRewards, before)
			if purchase.coins > 0 then
				Analytics.earned(
					player,
					"Coins",
					purchase.coins,
					balance + purchase.coins,
					Enum.AnalyticsEconomyTransactionType.IAP,
					if purchase.premiumInstead then "PremiumInstead" else purchase.product.id
				)
			end
		end,

		stop = function()
			trove:Destroy()
		end,
	}
end

return GameAnalytics
