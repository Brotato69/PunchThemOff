--!strict

-- A player's saved data, and the rules for changing it (as in Bombastic). Plain tables and numbers, so every rule can
-- be tested. The server (PlayerData) loads and saves it with ProfileStore; the player's own screen gets a copy of what
-- it may show (`view`).
local BattlePass = require(script.Parent.BattlePass)
local BoostRules = require(script.Parent.BoostRules)
local Boxes = require(script.Parent.Boxes)
local Calendar = require(script.Parent.Calendar)
local Catalogue = require(script.Parent.Catalogue)
local Config = require(script.Parent.Parent.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local Offers = require(script.Parent.Offers)
local Quests = require(script.Parent.Quests)
local Seasons = require(script.Parent.Seasons)

local PlayerProfile = {}

export type Data = {
	-- Whether the player has punched the training dummy, which is the whole tutorial.
	tutorialDone: boolean,
	-- Matches won, players knocked off, and matches played.
	wins: number,
	knockOffs: number,
	matchesPlayed: number,
	-- The best score in a round of Punch Park (the lobby mini-game). It never counts toward match stats.
	parkBest: number,
	splashShotBest: number,
	popUpPunchBest: number,
	gloveSurvivalBest: number,
	-- Coins to spend (in the shop, from stage 8) and XP (for the Battle Pass, from stage 9), earned in matches; Punch
	-- Park pays a few coins too.
	coins: number,
	xp: number,
	-- The day (Calendar.dayOf) of the player's last match, for the first match of the day. 0: never.
	lastMatchDay: number,
	-- How many coins Punch Park paid on the day `parkCoinsDay`, for its daily limit.
	parkCoinsDay: number,
	parkCoinsToday: number,
	-- The player's switches in the settings window: whether the camera shakes and zooms on a hit, and whether the
	-- music and the sound effects play. All on for a new player.
	screenShake: boolean,
	music: boolean,
	soundEffects: boolean,
	-- The cosmetics they own and wear, and which of them are new to them (stage 8, see Cosmetics).
	locker: Cosmetics.Locker,
	-- Their Battle Pass this season (stage 9, see BattlePass), and their daily and weekly quests and boxes (see Quests).
	pass: BattlePass.PassData,
	quests: Quests.QuestData,
	-- How much coin boost time they have left, in seconds (stage 10). It runs down only while they are in the game.
	boostSeconds: number,
	-- The ids of their latest Robux purchases (at most Config.robux.receiptsKept), so a purchase that Roblox reports
	-- twice pays once.
	receipts: { string },
}

-- What the player's own screen sees of their data.
export type View = {
	tutorialDone: boolean,
	wins: number,
	knockOffs: number,
	matchesPlayed: number,
	parkBest: number,
	splashShotBest: number,
	popUpPunchBest: number,
	gloveSurvivalBest: number,
	coins: number,
	xp: number,
	screenShake: boolean,
	music: boolean,
	soundEffects: boolean,
	locker: Cosmetics.Locker,
	pass: BattlePass.PassData,
	quests: Quests.QuestData,
	-- When their coin boost runs out, in server time (Workspace:GetServerTimeNow()); 0 without one. It stays the same
	-- while they are in the game (that is when the boost runs), so the screen counts down by itself.
	boostEndsAt: number,
}

-- The switches in the settings window, as the screen names them when it asks the server to remember one.
export type Setting = "ScreenShake" | "Music" | "SoundEffects"

-- When something happened, as the game counts time: the day (Calendar.dayOf, for the first match of the day and the
-- daily quests), the week (Calendar.weekOf, for the weekly quests) and the Battle Pass season (Seasons.numberAt).
export type Moment = {
	day: number,
	week: number,
	season: number,
}

-- How one match went for a player, and what it paid them.
export type MatchResult = {
	won: boolean,
	knockOffs: number,
	coins: number,
	xp: number,
	-- Whether they walked or punched during the fight. Only such matches count for quests.
	tookPart: boolean,
	-- When it was played.
	at: Moment,
}

-- The bonuses a match pays on top: for the player's first match ever, and for their first match of the day.
export type MatchBonuses = {
	firstMatch: boolean,
	firstOfDay: boolean,
}

-- What a match earned a player on top of its payout (stage 9).
export type Gains = {
	-- The quests it finished (their ids, daily ones first), the coins and XP they paid together, and whether it finished
	-- this week's set of weekly quests (which gives a box).
	quests: { string },
	questCoins: number,
	questXp: number,
	setDone: boolean,
	-- The Battle Pass season it counted for (0: none), the tier before and after it, and the rewards it gave.
	season: number,
	tierBefore: number,
	tier: number,
	passRewards: { BattlePass.Given },
	-- The milestone titles it earned (Battle Pass titles are among passRewards).
	newTitles: { string },
}

-- What a player has after a match was counted (coins, XP, matches played and boxes to open), and what it earned them
-- on top of its payout.
export type Totals = {
	coins: number,
	xp: number,
	matchesPlayed: number,
	boxes: number,
	gains: Gains,
}

-- What opening a box did: what was in it (nil if the player had no box), the coins it turned into if they already
-- had it, and their coins and boxes after it.
export type BoxResult = {
	opened: Boxes.Opened?,
	coins: number,
	boxes: number,
}

-- What a Robux purchase of a developer product gave the player (stage 10).
export type Paid = {
	-- The product (see Offers.Product).
	product: Offers.Product,
	-- The coins it gave: a coin bundle's, or what a premium pass that could not be unlocked paid instead.
	coins: number,
	-- The boost time it added, in seconds.
	boostSeconds: number,
	-- Whether it unlocked the premium pass, with the rewards that gave at once; or whether it paid coins instead, and if
	-- so whether that was because the player had it already (else its season was over).
	premium: boolean,
	premiumRewards: { BattlePass.Given },
	premiumInstead: boolean,
	hadPremium: boolean,
	-- The player's coins after it.
	balance: number,
}

local COUNTERS = {
	"wins",
	"knockOffs",
	"matchesPlayed",
	"parkBest",
	"splashShotBest",
	"popUpPunchBest",
	"gloveSurvivalBest",
	"coins",
	"xp",
	"lastMatchDay",
	"parkCoinsDay",
	"parkCoinsToday",
}

function PlayerProfile.new(): Data
	return {
		tutorialDone = false,
		wins = 0,
		knockOffs = 0,
		matchesPlayed = 0,
		parkBest = 0,
		splashShotBest = 0,
		popUpPunchBest = 0,
		gloveSurvivalBest = 0,
		coins = 0,
		xp = 0,
		lastMatchDay = 0,
		parkCoinsDay = 0,
		parkCoinsToday = 0,
		screenShake = true,
		music = true,
		soundEffects = true,
		locker = Cosmetics.newLocker(),
		pass = BattlePass.new(0),
		quests = Quests.new(0, 0),
		boostSeconds = 0,
		receipts = {},
	}
end

-- Makes loaded data safe to use: anything missing (saved by an older version of the game) or of the wrong kind gets its
-- starting value, and counters are whole numbers that are not negative.
function PlayerProfile.repair(data: Data)
	local raw = data :: any
	for key, value in PlayerProfile.new() :: any do
		if typeof(raw[key]) ~= typeof(value) then
			raw[key] = value
		end
	end
	for _, key in COUNTERS do
		local count = raw[key]
		raw[key] = if count ~= count or count == math.huge or count < 0 then 0 else math.floor(count)
	end
	data.locker = Cosmetics.repair(raw.locker)
	data.pass = BattlePass.repair(raw.pass)
	data.quests = Quests.repair(raw.quests)
	data.boostSeconds = BoostRules.add(raw.boostSeconds, 0)
	local receipts: { string } = {}
	for _, id in raw.receipts do
		if type(id) == "string" then
			table.insert(receipts, id)
		end
	end
	data.receipts = receipts
end

-- The numbers the player's milestone titles are earned by (from their saved data, or the view of it).
function PlayerProfile.milestones(
	data: { wins: number, knockOffs: number, quests: Quests.QuestData }
): Cosmetics.Milestones
	return { wins = data.wins, knockOffs = data.knockOffs, questSets = data.quests.sets }
end

-- Gives the player every title whose milestone they have reached (when the data loads, in case a milestone was
-- lowered since they last played). Returns the new ones.
function PlayerProfile.unlockTitles(data: Data): { string }
	return Cosmetics.unlockTitles(data.locker, PlayerProfile.milestones(data))
end

-- The moment `unixTime` (seconds since 1970, as os.time() gives it), as the game counts time.
function PlayerProfile.momentOf(unixTime: number): Moment
	return {
		day = Calendar.dayOf(unixTime),
		week = Calendar.weekOf(unixTime),
		season = Seasons.numberAt(unixTime),
	}
end

-- Starts the new day's and week's quests and the new season's Battle Pass when `at` is in a new day, week or season.
-- Returns whether anything changed.
function PlayerProfile.refresh(data: Data, at: Moment): boolean
	local quests = Quests.refresh(data.quests, at.day, at.week)
	local pass = BattlePass.refresh(data.pass, at.season)
	return quests or pass
end

-- A copy of the locker for the screen: the server changes its own in place, and the copy shows what changed.
local function copyLocker(locker: Cosmetics.Locker): Cosmetics.Locker
	return {
		owned = table.clone(locker.owned),
		equipped = table.clone(locker.equipped),
		unseen = table.clone(locker.unseen),
	}
end

-- What the player's screen sees of their data, at `now` (in server time, Workspace:GetServerTimeNow()).
function PlayerProfile.view(data: Data, now: number): View
	return {
		tutorialDone = data.tutorialDone,
		wins = data.wins,
		knockOffs = data.knockOffs,
		matchesPlayed = data.matchesPlayed,
		parkBest = data.parkBest,
		splashShotBest = data.splashShotBest,
		popUpPunchBest = data.popUpPunchBest,
		gloveSurvivalBest = data.gloveSurvivalBest,
		coins = data.coins,
		xp = data.xp,
		screenShake = data.screenShake,
		music = data.music,
		soundEffects = data.soundEffects,
		locker = copyLocker(data.locker),
		pass = table.clone(data.pass),
		quests = Quests.copy(data.quests),
		boostEndsAt = if data.boostSeconds > 0 then now + data.boostSeconds else 0,
	}
end

-- The player punched the training dummy. Returns whether this was the first time.
function PlayerProfile.finishTutorial(data: Data, reward: number?): boolean
	if data.tutorialDone then
		return false
	end
	data.tutorialDone = true
	-- Same profile mutation as completion. Existing completed profiles never get paid again.
	local grant = reward or 0
	if grant == grant and grant > 0 and grant < math.huge then
		data.coins += math.clamp(math.floor(grant), 0, 25)
	end
	return true
end

local function whole(count: number): number
	return if count ~= count or count == math.huge then 0 else math.max(0, math.floor(count))
end

-- Which bonuses a match played on `day` pays on top: the first match ever, and the first match of that day.
function PlayerProfile.matchBonuses(data: Data, day: number): MatchBonuses
	return {
		firstMatch = data.matchesPlayed == 0,
		firstOfDay = data.lastMatchDay ~= day,
	}
end

-- Counts a finished match, with what it paid. A match the player took part in counts for their quests, which pay
-- their coins and XP at once. The match's XP and the quests' XP fill the Battle Pass, whose rewards are given as tiers
-- are reached. Returns what the match earned on top of its payout.
function PlayerProfile.recordMatch(data: Data, result: MatchResult): Gains
	local at = result.at
	PlayerProfile.refresh(data, at)
	local knockOffs = whole(result.knockOffs)
	data.matchesPlayed += 1
	if result.won then
		data.wins += 1
	end
	data.knockOffs += knockOffs
	data.coins += whole(result.coins)
	data.xp += whole(result.xp)
	data.lastMatchDay = whole(at.day)

	local gains: Gains = {
		quests = {},
		questCoins = 0,
		questXp = 0,
		setDone = false,
		season = at.season,
		tierBefore = BattlePass.tierOf(data.pass.xp),
		tier = 0,
		passRewards = {},
		newTitles = {},
	}
	if result.tookPart then
		local finished = Quests.record(data.quests, {
			played = 1,
			knockOffs = knockOffs,
			wins = if result.won then 1 else 0,
		})
		for _, quest in finished.quests do
			table.insert(gains.quests, quest.id)
			gains.questCoins += quest.coins
			gains.questXp += quest.xp
		end
		gains.setDone = finished.set
		data.coins += gains.questCoins
		data.xp += gains.questXp
	end

	local season = Seasons.get(at.season)
	if season ~= nil then
		BattlePass.addXp(data.pass, whole(result.xp) + gains.questXp)
		gains.passRewards = BattlePass.giveDue(data.pass, season, data)
	end
	gains.tier = BattlePass.tierOf(data.pass.xp)
	gains.newTitles = PlayerProfile.unlockTitles(data)
	return gains
end

-- What the player has now, after a match was counted, with what it earned them on top of its payout.
function PlayerProfile.totals(data: Data, gains: Gains): Totals
	return {
		coins = data.coins,
		xp = data.xp,
		matchesPlayed = data.matchesPlayed,
		boxes = data.quests.boxes,
		gains = gains,
	}
end

-- The player bought the premium pass of the season `at` is in: it is theirs, with every premium reward of the tiers
-- they reached and the instant tier-1 reward. Returns the rewards given, or nil if they already had it or that season
-- has no pass.
function PlayerProfile.unlockPremium(data: Data, at: Moment): { BattlePass.Given }?
	PlayerProfile.refresh(data, at)
	local season = Seasons.get(at.season)
	if season == nil or not BattlePass.unlockPremium(data.pass) then
		return nil
	end
	return BattlePass.giveDue(data.pass, season, data)
end

-- Opens one of the player's boxes with `random`.
function PlayerProfile.openBox(data: Data, random: Random): BoxResult
	local quests = data.quests
	local opened: Boxes.Opened? = nil
	if quests.boxes > 0 then
		opened = Boxes.open(data, random)
		if opened ~= nil then
			quests.boxes -= 1
		end
	end
	return { opened = opened, coins = data.coins, boxes = quests.boxes }
end

-- The player looked at the Battle Pass. Returns whether that changed anything.
function PlayerProfile.markPassSeen(data: Data): boolean
	return BattlePass.markSeen(data.pass)
end

-- Pays the coins a round of Punch Park earned on `day`, up to `perDay` coins a day. Returns the coins paid, and whether
-- the daily limit held some or all of them back.
function PlayerProfile.payPark(data: Data, coins: number, day: number, perDay: number): (number, boolean)
	if data.parkCoinsDay ~= day then
		data.parkCoinsDay = whole(day)
		data.parkCoinsToday = 0
	end
	local earned = whole(coins)
	local paid = math.min(earned, math.max(0, perDay - data.parkCoinsToday))
	data.parkCoinsToday += paid
	data.coins += paid
	return paid, paid < earned
end

-- Counts a finished round of Punch Park. Returns whether it beat the player's best score.
function PlayerProfile.recordParkScore(data: Data, score: number): boolean
	local points = whole(score)
	if points <= data.parkBest then
		return false
	end
	data.parkBest = points
	return true
end

-- Keep old moving-board best intact. Scores from different games are not comparable.
function PlayerProfile.parkModeBest(data: Data, mode: string): number?
	if mode == "SplashShot" then
		return data.splashShotBest
	end
	if mode == "PopUpPunch" then
		return data.popUpPunchBest
	end
	if mode == "GloveSurvival" then
		return data.gloveSurvivalBest
	end
	return nil
end

function PlayerProfile.recordParkMode(data: Data, mode: string, score: number): boolean
	local best = PlayerProfile.parkModeBest(data, mode)
	local points = whole(score)
	if best == nil or points <= best then
		return false
	end
	if mode == "SplashShot" then
		data.splashShotBest = points
	elseif mode == "PopUpPunch" then
		data.popUpPunchBest = points
	elseif mode == "GloveSurvival" then
		data.gloveSurvivalBest = points
	end
	return true
end

local SETTINGS: { Setting } = { "ScreenShake", "Music", "SoundEffects" }
PlayerProfile.SETTINGS = SETTINGS

-- Turns one of the player's switches on or off. Returns whether it changed.
function PlayerProfile.setSetting(data: Data, setting: Setting, on: boolean): boolean
	if setting == "ScreenShake" then
		if data.screenShake == on then
			return false
		end
		data.screenShake = on
	elseif setting == "Music" then
		if data.music == on then
			return false
		end
		data.music = on
	else
		if data.soundEffects == on then
			return false
		end
		data.soundEffects = on
	end
	return true
end

-- What the coins a match pays the player are multiplied by right now: the boost's factor while they have boost time,
-- 1 without.
function PlayerProfile.boostFactor(data: Data): number
	return BoostRules.factor(data.boostSeconds, Config.robux.boost.factor)
end

-- `seconds` of being in the game have passed: the boost runs down. Returns whether this ran it out.
function PlayerProfile.tickBoost(data: Data, seconds: number): boolean
	if data.boostSeconds <= 0 then
		return false
	end
	data.boostSeconds = BoostRules.tick(data.boostSeconds, seconds)
	return data.boostSeconds <= 0
end

-- Whether the Robux purchase `purchaseId` was paid already.
function PlayerProfile.hasReceipt(data: Data, purchaseId: string): boolean
	return table.find(data.receipts, purchaseId) ~= nil
end

-- Pays a Robux purchase of a developer product (`purchaseId` is Roblox's id for it): a coin bundle's coins, boost time,
-- or the premium pass of the season `at` is in, with every premium reward of the tiers the player reached. A premium
-- pass that cannot be unlocked (they have it already, or the purchase is for another season) pays `insteadCoins`
-- coins instead, so a purchase is never lost. Returns what it gave, or nil if this purchase was paid already.
function PlayerProfile.payReceipt(
	data: Data,
	purchaseId: string,
	product: Offers.Product,
	at: Moment,
	settings: Config.RobuxSettings
): Paid?
	if PlayerProfile.hasReceipt(data, purchaseId) then
		return nil
	end
	local paid: Paid = {
		product = product,
		coins = whole(product.coins),
		boostSeconds = BoostRules.add(product.boostSeconds, 0),
		premium = false,
		premiumRewards = {},
		premiumInstead = false,
		hadPremium = false,
		balance = 0,
	}
	if product.premiumSeason > 0 then
		local thisSeason = product.premiumSeason == at.season
		local given = if thisSeason then PlayerProfile.unlockPremium(data, at) else nil
		if given ~= nil then
			paid.premium = true
			paid.premiumRewards = given
		else
			paid.premiumInstead = true
			paid.hadPremium = thisSeason and data.pass.premium
			paid.coins += whole(settings.premium.insteadCoins)
		end
	end
	data.coins += paid.coins
	data.boostSeconds = BoostRules.add(data.boostSeconds, paid.boostSeconds)
	table.insert(data.receipts, purchaseId)
	while #data.receipts > math.max(1, settings.receiptsKept) do
		table.remove(data.receipts, 1)
	end
	paid.balance = data.coins
	return paid
end

-- Gives the player a Robux-only cosmetic whose game pass they own. Returns whether it is new to them.
function PlayerProfile.grantExclusive(data: Data, id: string): boolean
	local item = Catalogue.item(id)
	if item == nil or item.source ~= "Robux" then
		return false
	end
	return Cosmetics.grant(data.locker, id)
end

-- The name a player's own view is sent to their screen under. It holds their id, so nobody else's screen gets it.
function PlayerProfile.syncKey(userId: number): string
	return `profile_{userId}`
end

return PlayerProfile
