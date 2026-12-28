--!strict

-- Loads, changes and saves every player's data with ProfileStore (adapted from Bombastic).
--
-- Every few seconds it also looks whether a new day, week or Battle Pass season has started, so each player's screen
-- shows the new quests and the new pass straight away (see PlayerProfile.refresh), and runs down the coin boost of
-- every player here (it only runs while they are in the game).
--
-- A Robux purchase is only reported as paid once it is in the saved data, so it can never be lost or paid twice.
-- Everything is saved when the player leaves, every few minutes, and right after anything that matters: a match, a
-- purchase, a box.
--
-- A match and a purchase change a lot at once (coins, XP, quests, tiers). They count completely or not at all (see Draft).
-- What comes after that, telling the player's screen and writing the log, can never undo it.
--
-- Data is only ever used after it has loaded. If it cannot be loaded the player is told, and sent away a few seconds
-- later instead of playing on with empty data, which would later overwrite their real save. Only one server at a time
-- can have a player's data (a session lock), so nothing can be counted twice.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local Calendar = require(ReplicatedStorage.Shared.Game.Calendar)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Charm = require(ReplicatedStorage.Packages.Charm)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Quests = require(ReplicatedStorage.Shared.Game.Quests)
local RewardNotes = require(ReplicatedStorage.Shared.Game.RewardNotes)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)
local Trove = require(ReplicatedStorage.Packages.Trove)
local DevHooks = require(script.Parent.Parent.DevHooks)
local Draft = require(script.Parent.Draft)
local PlayerDataApi = require(script.Parent.PlayerDataApi)
local ProfileLoader = require(script.Parent.ProfileLoader)
local SaveWait = require(script.Parent.SaveWait)

type Profile = ProfileStore.Profile<PlayerProfile.Data>

-- (Defined in PlayerDataApi, so a service that only asks does not have to load the data library.)
export type PlayerData = PlayerDataApi.PlayerData

type View = {
	get: () -> PlayerProfile.View,
	set: (view: PlayerProfile.View) -> (),
}

local KICK_MESSAGE_LOAD_FAILED = "Your data could not be loaded. Please rejoin in a moment."
local KICK_MESSAGE_SESSION_ENDED = "Your data session ended. Please rejoin."
-- Starting a player's data session can fail for a moment (for example when they leave and rejoin very fast).
local LOAD_ATTEMPTS = 5
local LOAD_RETRY_SECONDS = 1.5
local LOAD_POLL_SECONDS = 0.1
-- While a Robux purchase waits to be saved: how often to look whether it is, and how long the first save gets before
-- another is asked for (the gap doubles each time, up to the longest). Roblox allows one write to the same player's
-- data every 6 seconds, so saves asked for by several purchases at once are spaced out by more than that.
local SAVE_TIMING: SaveWait.Timing = {
	pollSeconds = 0.25,
	firstRetrySeconds = 10,
	maxRetrySeconds = 60,
}
local SAVE_GAP_SECONDS = 7

local PlayerDataModule = {}

-- Starts looking after players' data. Returns the object the rest of the game uses.
function PlayerDataModule.start(): PlayerData
	local trove = Trove.new()

	-- Studio gets its own store, so test data never mixes with real players' data.
	local storeName = if RunService:IsStudio() then Config.data.studioStoreName else Config.data.storeName
	local store = ProfileStore.New(storeName, PlayerProfile.new())

	local profiles: { [Player]: Profile } = {}
	local views: { [Player]: View } = {}
	-- What boxes hold is drawn with this.
	local random = Random.new()
	-- What to do with a leaving player before their data is put away (see `onLeaving`).
	local leavingHooks: { (player: Player) -> () } = {}
	-- When each player's coin boost was last run down (os.clock()).
	local boostClock: { [Player]: number } = {}
	-- Per player, asks for a save of their data, spaced out (see SaveWait.spaced).
	local saveAskers: { [Player]: () -> boolean } = {}

	-- Runs the player's coin boost down by the time since it was last run down. Returns whether that ran it out.
	local function settleBoost(player: Player): boolean
		local profile = profiles[player]
		local now = os.clock()
		local last = boostClock[player] or now
		boostClock[player] = now
		return profile ~= nil and PlayerProfile.tickBoost(profile.Data, now - last)
	end

	-- Tells the player's screen what their data looks like now.
	local function publish(player: Player)
		local profile, view = profiles[player], views[player]
		if profile ~= nil and view ~= nil then
			settleBoost(player)
			view.set(PlayerProfile.view(profile.Data, Workspace:GetServerTimeNow()))
		end
	end

	-- Tells the player's screen that their data is not available, gives them a few seconds to read it, and then sends
	-- them out. Playing on without saved data is not allowed, because it could overwrite their real save later.
	local function sendAway(player: Player, message: string)
		for _ = 1, Config.data.failedNoticeSeconds do
			if player.Parent ~= Players then
				return
			end
			-- Said every second, in case the player's screen was not ready to listen yet.
			Net.dataFailed:fire(player)
			task.wait(1)
		end
		if player.Parent == Players then
			player:Kick(message)
		end
	end

	local function load(player: Player)
		-- Every way this can fail is caught inside (see ProfileLoader): the player ends up with their data, or is told
		-- they have none. Never with nothing and no word.
		local profile = ProfileLoader.load({
			who = player.Name,
			start = function(): Profile?
				-- (ProfileStore describes its data type a little differently from ours, so it is named here once.)
				return store:StartSessionAsync(tostring(player.UserId), {
					Cancel = function()
						return player.Parent ~= Players
					end,
				}) :: any
			end,
			prepare = function(loaded: Profile)
				-- Tying the save to the player's id lets Roblox find and delete it if the player asks for that.
				loaded:AddUserId(player.UserId)
				PlayerProfile.repair(loaded.Data)
				-- (A new day, week or season may have started since the player last played.)
				PlayerProfile.refresh(loaded.Data, PlayerProfile.momentOf(os.time()))
				-- (A title whose milestone was lowered since the player last played is theirs now.)
				PlayerProfile.unlockTitles(loaded.Data)
			end,
			release = function(loaded: Profile)
				loaded:EndSession()
			end,
			stillHere = function(): boolean
				return player.Parent == Players
			end,
			attempts = LOAD_ATTEMPTS,
			retrySeconds = LOAD_RETRY_SECONDS,
		})

		if profile == nil then
			-- Another server is holding this data, the game is shutting down, or Roblox's data service is failing.
			if player.Parent == Players then
				sendAway(player, KICK_MESSAGE_LOAD_FAILED)
			end
			return
		end

		profile.OnSessionEnd:Connect(function()
			profiles[player] = nil
			views[player] = nil
			boostClock[player] = nil
			saveAskers[player] = nil
			if player.Parent == Players then
				task.spawn(sendAway, player, KICK_MESSAGE_SESSION_ENDED)
			end
		end)

		if player.Parent ~= Players then
			profile:EndSession()
			return
		end

		local get, set = Charm.signal(PlayerProfile.view(profile.Data, Workspace:GetServerTimeNow()))
		boostClock[player] = os.clock()
		profiles[player] = profile
		views[player] = {
			get = get,
			set = function(view: PlayerProfile.View)
				set(view)
			end,
		}
		Log.info("Data", `Loaded {player.Name}'s data ({profile.Data.wins} wins, {profile.Data.coins} coins)`)
	end

	trove:Connect(Players.PlayerAdded, function(player: Player)
		task.spawn(load, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	-- A new day, week or season starts for everyone at the same moment: the quests and the pass of the players here
	-- start again then, without waiting for their next match. Both loops run for the whole life of the server, so a
	-- failure is logged and they carry on, and one player's data failing never holds up the others.
	trove:Add(Safely.loop("Data", Config.quests.refreshSeconds, function()
		local now = PlayerProfile.momentOf(os.time())
		Safely.each("Data", profiles, function(player: Player, profile: Profile)
			if PlayerProfile.refresh(profile.Data, now) then
				publish(player)
			end
		end)
	end))

	-- The coin boost runs down while the player is in the game; their screen is told when it runs out.
	trove:Add(Safely.loop("Data", Config.robux.boostTickSeconds, function()
		Safely.each("Data", profiles, function(player: Player)
			if settleBoost(player) then
				publish(player)
				Log.info("Shop", `{player.Name}'s coin boost ran out`)
			end
		end)
	end))

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		local profile = profiles[player]
		if profile == nil then
			return
		end
		-- Anything still owed to the player (the match they are leaving) is counted first, then their data is saved.
		-- Each hook is guarded on its own, so a failing one never keeps their data from being saved.
		for _, hook in leavingHooks do
			Safely.run("Data", function()
				hook(player)
			end)
		end
		-- (The boost time they used up to now is counted before the save.)
		settleBoost(player)
		profile:EndSession()
	end)

	-- Writes the Battle Pass rewards a player was given to the Output.
	local function logRewards(player: Player, given: { BattlePass.Given })
		for _, reward in given do
			local item = if reward.item ~= nil then Catalogue.item(reward.item) else nil
			local what = if item ~= nil then item.name else `{reward.coins} coins`
			local had = if item ~= nil and reward.coins > 0 then ` (already had it: {reward.coins} coins)` else ""
			Log.info("Pass", `{player.Name} got tier {reward.tier} {reward.track}: {what}{had}`)
		end
	end

	-- Tells the player's screen about rewards they were given outside a match (for the pop-ups in the lobby).
	local function announce(player: Player, given: { BattlePass.Given })
		local notes = RewardNotes.fromPass(given)
		if #notes > 0 then
			Net.rewards:fire(player, notes)
		end
	end

	local self = {} :: PlayerData

	function self.waitUntilLoaded(player: Player): boolean
		while profiles[player] == nil and player.Parent == Players do
			task.wait(LOAD_POLL_SECONDS)
		end
		return profiles[player] ~= nil
	end

	function self.isReady(player: Player): boolean
		local profile = profiles[player]
		return profile ~= nil and profile:IsActive()
	end

	function self.viewGetter(player: Player): (() -> PlayerProfile.View)?
		local view = views[player]
		return if view ~= nil then view.get else nil
	end

	function self.tutorialDone(player: Player): boolean?
		local profile = profiles[player]
		return if profile ~= nil then profile.Data.tutorialDone else nil
	end

	function self.finishTutorial(player: Player, reward: number?): boolean
		local profile = profiles[player]
		if profile == nil or not PlayerProfile.finishTutorial(profile.Data, reward) then
			return false
		end
		publish(player)
		-- Saved straight away, so leaving at once does not show the tutorial a second time.
		profile:Save()
		Log.info("Data", `{player.Name} is done with the tutorial`)
		return true
	end

	function self.matchBonuses(player: Player, day: number): PlayerProfile.MatchBonuses?
		local profile = profiles[player]
		return if profile ~= nil then PlayerProfile.matchBonuses(profile.Data, day) else nil
	end

	function self.recordMatch(player: Player, result: PlayerProfile.MatchResult): PlayerProfile.Totals?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local saved = profile.Data
		local gains = Draft.change(saved, function(draft: PlayerProfile.Data): PlayerProfile.Gains
			return PlayerProfile.recordMatch(draft, result)
		end)
		Safely.run("Data", function()
			publish(player)
			Log.info(
				"Data",
				`{player.Name}: {saved.matchesPlayed} played, {saved.wins} won, {saved.knockOffs} knock-offs, {saved.coins} coins, {saved.xp} XP`
			)
			for _, id in gains.quests do
				local quest = Quests.find(id)
				if quest ~= nil then
					Log.info("Quests", `{player.Name} finished {id}: {quest.coins} coins and {quest.xp} XP`)
				end
			end
			if gains.setDone then
				Log.info("Quests", `{player.Name} finished every weekly quest: a box ({saved.quests.boxes} to open)`)
			end
			if gains.tier > gains.tierBefore then
				Log.info(
					"Pass",
					`{player.Name} reached tier {gains.tier} of season {gains.season} ({saved.pass.xp} XP)`
				)
			end
			logRewards(player, gains.passRewards)
			for _, id in gains.newTitles do
				local item = Catalogue.item(id)
				Log.info("Data", `{player.Name} earned the title {if item ~= nil then item.name else id}`)
			end
		end)
		-- Saved right after the match, so a server that crashes costs its players at most the match they are in. A
		-- moment later, because a player who is leaving has their data put away (and saved) in this same moment, and
		-- one save is enough.
		task.defer(function()
			if profiles[player] == profile and profile:IsActive() then
				profile:Save()
			end
		end)
		return PlayerProfile.totals(saved, gains)
	end

	function self.recordParkRound(player: Player, score: number, coins: number): PlayerDataApi.ParkRound?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local saved = profile.Data
		local beaten = PlayerProfile.recordParkScore(saved, score)
		local paid, capped = PlayerProfile.payPark(saved, coins, Calendar.dayOf(os.time()), Config.park.coinsPerDay)
		if beaten or paid > 0 then
			publish(player)
		end
		if beaten then
			Log.info("Data", `{player.Name} set a new Punch Park best: {saved.parkBest}`)
		end
		return { best = saved.parkBest, beaten = beaten, coins = paid, capped = capped, balance = saved.coins }
	end

	function self.recordParkMode(player: Player, mode: string, score: number, coins: number): PlayerDataApi.ParkRound?
		local profile = profiles[player]
		if profile == nil or PlayerProfile.parkModeBest(profile.Data, mode) == nil then
			return nil
		end
		local saved = profile.Data
		local beaten = PlayerProfile.recordParkMode(saved, mode, score)
		local paid, capped = PlayerProfile.payPark(
			saved,
			math.clamp(coins, 0, Config.park.coinsPerRound),
			Calendar.dayOf(os.time()),
			Config.park.coinsPerDay
		)
		if beaten or paid > 0 then
			publish(player)
		end
		return {
			best = PlayerProfile.parkModeBest(saved, mode) or 0,
			beaten = beaten,
			coins = paid,
			capped = capped,
			balance = saved.coins,
		}
	end

	function self.parkModeBest(player: Player, mode: string): number?
		local profile = profiles[player]
		return if profile ~= nil then PlayerProfile.parkModeBest(profile.Data, mode) else nil
	end

	function self.parkBest(player: Player): number?
		local profile = profiles[player]
		return if profile ~= nil then profile.Data.parkBest else nil
	end

	function self.setSetting(player: Player, setting: PlayerProfile.Setting, on: boolean): boolean
		local profile = profiles[player]
		if profile == nil or not PlayerProfile.setSetting(profile.Data, setting, on) then
			return false
		end
		publish(player)
		return true
	end

	function self.buy(player: Player, id: string): PlayerDataApi.Purchase?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local saved = profile.Data
		local before = saved.coins
		local result: Cosmetics.BuyResult = Cosmetics.buy(saved, id)
		if result == "Bought" then
			publish(player)
			-- Saved straight away, so coins spent are never lost if the server stops before the next save.
			profile:Save()
		end
		local purchase: PlayerDataApi.Purchase =
			{ result = result, price = before - saved.coins, balance = saved.coins }
		return purchase
	end

	function self.equip(player: Player, category: Catalogue.Category, id: string): Cosmetics.EquipResult?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local locker = profile.Data.locker
		local before = locker.equipped[category]
		local result: Cosmetics.EquipResult = Cosmetics.equip(locker, category, id)
		if result == "Equipped" and locker.equipped[category] ~= before then
			publish(player)
		end
		return result
	end

	function self.markSeen(player: Player, category: Catalogue.Category): boolean
		local profile = profiles[player]
		if profile == nil or not Cosmetics.markSeen(profile.Data.locker, category) then
			return false
		end
		publish(player)
		return true
	end

	function self.equipped(player: Player): { [string]: string }?
		local profile = profiles[player]
		return if profile ~= nil then table.clone(profile.Data.locker.equipped) else nil
	end

	function self.openBox(player: Player): PlayerProfile.BoxResult?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local result = PlayerProfile.openBox(profile.Data, random)
		local opened = result.opened
		if opened ~= nil then
			publish(player)
			-- Saved straight away, so what was in the box is never lost if the server stops before the next save.
			profile:Save()
			local item = Catalogue.item(opened.item)
			local name = if item ~= nil then `{item.name} ({item.rarity})` else opened.item
			local had = if opened.coins > 0 then `, already had it: {opened.coins} coins` else ""
			Log.info("Boxes", `{player.Name} opened a box: {name}{had} ({result.boxes} left)`)
		end
		return result
	end

	function self.markPassSeen(player: Player): boolean
		local profile = profiles[player]
		if profile == nil or not PlayerProfile.markPassSeen(profile.Data) then
			return false
		end
		publish(player)
		return true
	end

	function self.unlockPremium(player: Player): { BattlePass.Given }?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local given = PlayerProfile.unlockPremium(profile.Data, PlayerProfile.momentOf(os.time()))
		if given == nil then
			return nil
		end
		publish(player)
		profile:Save()
		Log.info("Pass", `{player.Name} has the premium pass of season {profile.Data.pass.season}`)
		logRewards(player, given)
		announce(player, given)
		return given
	end

	function self.boostFactor(player: Player): number
		local profile = profiles[player]
		if profile == nil then
			return 1
		end
		settleBoost(player)
		return PlayerProfile.boostFactor(profile.Data)
	end

	function self.payReceipt(
		userId: number,
		purchaseId: string,
		product: Offers.Product
	): (boolean, PlayerProfile.Paid?)
		local player = Players:GetPlayerByUserId(userId)
		if player == nil or not self.waitUntilLoaded(player) then
			return false, nil
		end
		local profile = profiles[player]
		if profile == nil or not profile:IsActive() then
			return false, nil
		end
		settleBoost(player)
		local paid = Draft.change(profile.Data, function(draft: PlayerProfile.Data): PlayerProfile.Paid?
			return PlayerProfile.payReceipt(draft, purchaseId, product, PlayerProfile.momentOf(os.time()), Config.robux)
		end)
		if paid ~= nil then
			Safely.run("Shop", function()
				publish(player)
				Log.info("Shop", `{player.Name} bought {product.id} with Robux ({paid.balance} coins now)`)
				if paid.premium then
					Log.info("Pass", `{player.Name} has the premium pass of season {profile.Data.pass.season}`)
					logRewards(player, paid.premiumRewards)
				elseif paid.premiumInstead then
					Log.info("Shop", `{player.Name} could not get {product.id}, so got {paid.coins} coins instead`)
				end
			end)
		end

		-- Roblox is told the purchase is paid only once it is in the saved data. If saving fails for the whole session,
		-- Roblox offers the purchase again when the player next joins, and it is paid then (it was never saved).
		local askSave = saveAskers[player]
		if askSave == nil then
			askSave = SaveWait.spaced(function()
				if profile:IsActive() then
					profile:Save()
				end
			end, SAVE_GAP_SECONDS, os.clock)
			saveAskers[player] = askSave
		end
		local saved = SaveWait.untilSaved({
			isActive = function(): boolean
				return profile:IsActive()
			end,
			isSaved = function(): boolean
				local receipts = (profile.LastSavedData :: any).receipts
				return type(receipts) == "table" and table.find(receipts, purchaseId) ~= nil
			end,
			save = askSave :: () -> boolean,
			wait = function(seconds: number)
				task.wait(seconds)
			end,
			now = os.clock,
		}, SAVE_TIMING)
		if saved then
			return true, paid
		end
		return false, nil
	end

	function self.grantExclusive(player: Player, id: string): boolean?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local new = PlayerProfile.grantExclusive(profile.Data, id)
		if new then
			publish(player)
			-- Saved straight away: it was paid for.
			profile:Save()
			local item = Catalogue.item(id)
			Log.info("Shop", `{player.Name} owns the game pass of {if item ~= nil then item.name else id}`)
		end
		return new
	end

	function self.onLeaving(hook: (player: Player) -> ())
		table.insert(leavingHooks, hook)
	end

	function self.stop()
		trove:Destroy()
		for _, profile in profiles do
			profile:EndSession()
		end
	end

	-- Studio only: gives a player coins, or an item (as a Battle Pass reward will), to test the shop and the Locker.
	-- Returns the player's coins, or whether they got the item; nil if their data is not loaded.
	DevHooks.add("Coins", function(player: Player, coins: number): number?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		profile.Data.coins += math.max(0, math.floor(coins))
		publish(player)
		return profile.Data.coins
	end)
	DevHooks.add("Grant", function(player: Player, id: string): boolean?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local granted = Cosmetics.grant(profile.Data.locker, id)
		if granted then
			publish(player)
		end
		return granted
	end)
	-- Studio only: gives a player XP for this season's Battle Pass (as a match would, without quests), to test its
	-- tiers and rewards. Returns their tier after it, or nil if their data is not loaded or this season has no pass.
	DevHooks.add("PassXp", function(player: Player, xp: number): number?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local saved = profile.Data
		local now = PlayerProfile.momentOf(os.time())
		PlayerProfile.refresh(saved, now)
		local season = Seasons.get(now.season)
		if season == nil then
			return nil
		end
		local before = BattlePass.tierOf(saved.pass.xp)
		saved.xp += math.max(0, math.floor(xp))
		BattlePass.addXp(saved.pass, xp)
		local given = BattlePass.giveDue(saved.pass, season, saved)
		publish(player)
		logRewards(player, given)
		local tier = BattlePass.tierOf(saved.pass.xp)
		local notes = RewardNotes.fromPass(given)
		if tier > before then
			table.insert(notes, 1, RewardNotes.tierReached(tier))
		end
		if #notes > 0 then
			Net.rewards:fire(player, notes)
		end
		return tier
	end)
	-- Studio only: as if the player bought this season's premium pass (stage 10 sells it). Returns how many rewards it
	-- gave, or nil if they already had it.
	DevHooks.add("Premium", function(player: Player): number?
		local given = self.unlockPremium(player)
		return if given ~= nil then #given else nil
	end)
	-- Studio only: gives a player boxes, as finishing the weekly quests does. Returns how many they have.
	DevHooks.add("Box", function(player: Player, count: number): number?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		profile.Data.quests.boxes += math.max(0, math.floor(count))
		publish(player)
		return profile.Data.quests.boxes
	end)
	-- Studio only: sets how far a player is with a quest (its id), to test the quests without playing every match.
	-- Returns whether there is such a quest. The quest is done at its next match if this reaches its goal.
	DevHooks.add("QuestProgress", function(player: Player, id: string, progress: number): boolean?
		local profile = profiles[player]
		if profile == nil then
			return nil
		end
		local quest = Quests.find(id)
		if quest == nil then
			return false
		end
		local saved = profile.Data
		PlayerProfile.refresh(saved, PlayerProfile.momentOf(os.time()))
		saved.quests.progress[id] = math.clamp(math.floor(progress), 0, quest.goal)
		publish(player)
		return true
	end)

	return self
end

return PlayerDataModule
