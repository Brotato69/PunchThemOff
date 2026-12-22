--!strict

-- What the game tells Roblox's analytics (through Analytics): the coins and XP that matches, quests, the Battle Pass,
-- boxes and Punch Park pay, the coins bought with Robux (Roblox counts the Robux itself), the coins spent in the shop,
-- a new player's first steps (the onboarding funnel), every fighter's match (in it, took part, still there at the end),
-- the Battle Pass tiers players reach (a funnel per season), how long fights last, punches thrown and missed, glove
-- clashes (see PunchTally), knock-offs, players leaving a match early, how many matches players play in a row, weekly
-- quest sets finished, what boxes hold, and how often the referee put a player right. It only listens, and never
-- changes the game.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local Boxes = require(ReplicatedStorage.Shared.Game.Boxes)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Payout = require(ReplicatedStorage.Shared.Game.Payout)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Quests = require(ReplicatedStorage.Shared.Game.Quests)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local Fighters = require(script.Parent.Parent.Match.Fighters)
local MatchListener = require(script.Parent.Parent.Match.MatchListener)
local PayoutService = require(script.Parent.Parent.Match.PayoutService)
local Analytics = require(script.Parent.Analytics)
local PunchTally = require(script.Parent.PunchTally)

type State = MatchMachine.State

export type GameAnalytics = MatchListener.Listener & {
	-- A player punched the training dummy for the first time (the tutorial).
	tutorialDone: (player: Player) -> (),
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
	-- A round of Punch Park paid coins; `balance` is the player's coins after it.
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

local GameAnalytics = {}

function GameAnalytics.start(data: PlayerDataApi.PlayerData, fighters: Fighters.Fighters): GameAnalytics
	local trove = Trove.new()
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

	-- A new player's first step. Players who played two matches or more are past the onboarding.
	local function joined(player: Player)
		if not data.waitUntilLoaded(player) then
			return
		end
		local played = matchesPlayed(player)
		if played ~= nil and played < 2 then
			Analytics.onboarding(player, Analytics.Onboarding.Joined)
		end
	end
	trove:Connect(Players.PlayerAdded, function(player: Player)
		task.spawn(joined, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	-- (Players.PlayerRemoving: a player who leaves ends their run of matches.)
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		endStreak(player)
	end)

	local function matchStarted(state: State)
		matchId = HttpService:GenerateGUID(false)
		fightStartedAt = nil
		punches.clear()
		for _, player in Players:GetPlayers() do
			local userId = player.UserId
			if table.find(state.fighters, userId) == nil then
				-- In the server but not in this match (AFK, or just arrived): their run of matches is over.
				endStreak(player)
				continue
			end
			streaks[userId] = (streaks[userId] or 0) + 1
			Analytics.matchStep(player, matchId, Analytics.MatchStep.Started)
			local played = matchesPlayed(player)
			if played == 0 then
				Analytics.onboarding(player, Analytics.Onboarding.FirstMatchStarted)
			elseif played == 1 then
				Analytics.onboarding(player, Analytics.Onboarding.SecondMatchStarted)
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
		if state.phase == previous.phase then
			return
		end
		if state.phase == Phase.Intro then
			matchStarted(state)
		elseif state.phase == Phase.Fight then
			fightStartedAt = os.clock()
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
		if report.stayed and report.totals.matchesPlayed == 1 then
			Analytics.onboarding(player, Analytics.Onboarding.FirstMatchFinished)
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
			Analytics.onboarding(player, Analytics.Onboarding.PunchedDummy)
		end,
		thrown = function(userId: number)
			if inFight(userId) then
				punches.thrown(userId)
			end
		end,
		landed = function(userId: number)
			if inFight(userId) then
				punches.landed(userId)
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
