--!strict

-- A player's saved data, and the rules for changing it (as in Bombastic). Plain tables and numbers, so every rule can
-- be tested. The server (PlayerData) loads and saves it with ProfileStore; the player's own screen gets a copy of what
-- it may show (`view`).
local BattlePass = require(script.Parent.BattlePass)
local Boxes = require(script.Parent.Boxes)
local Calendar = require(script.Parent.Calendar)
local Cosmetics = require(script.Parent.Cosmetics)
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
}

-- What the player's own screen sees of their data.
export type View = {
	tutorialDone: boolean,
	wins: number,
	knockOffs: number,
	matchesPlayed: number,
	parkBest: number,
	coins: number,
	xp: number,
	screenShake: boolean,
	music: boolean,
	soundEffects: boolean,
	locker: Cosmetics.Locker,
	pass: BattlePass.PassData,
	quests: Quests.QuestData,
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

local COUNTERS = {
	"wins",
	"knockOffs",
	"matchesPlayed",
	"parkBest",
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

function PlayerProfile.view(data: Data): View
	return {
		tutorialDone = data.tutorialDone,
		wins = data.wins,
		knockOffs = data.knockOffs,
		matchesPlayed = data.matchesPlayed,
		parkBest = data.parkBest,
		coins = data.coins,
		xp = data.xp,
		screenShake = data.screenShake,
		music = data.music,
		soundEffects = data.soundEffects,
		locker = copyLocker(data.locker),
		pass = table.clone(data.pass),
		quests = Quests.copy(data.quests),
	}
end

-- The player punched the training dummy. Returns whether this was the first time.
function PlayerProfile.finishTutorial(data: Data): boolean
	if data.tutorialDone then
		return false
	end
	data.tutorialDone = true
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

-- The name a player's own view is sent to their screen under. It holds their id, so nobody else's screen gets it.
function PlayerProfile.syncKey(userId: number): string
	return `profile_{userId}`
end

return PlayerProfile
