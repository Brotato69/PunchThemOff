--!strict

-- A player's saved data, and the rules for changing it (as in Bombastic). Plain tables and numbers, so every rule can
-- be tested. The server (PlayerData) loads and saves it with ProfileStore; the player's own screen gets a copy of what
-- it may show (`view`).
local Cosmetics = require(script.Parent.Cosmetics)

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
}

-- The switches in the settings window, as the screen names them when it asks the server to remember one.
export type Setting = "ScreenShake" | "Music" | "SoundEffects"

-- How one match went for a player, and what it paid them.
export type MatchResult = {
	won: boolean,
	knockOffs: number,
	coins: number,
	xp: number,
	-- The day it was played (Calendar.dayOf).
	day: number,
}

-- The bonuses a match pays on top: for the player's first match ever, and for their first match of the day.
export type MatchBonuses = {
	firstMatch: boolean,
	firstOfDay: boolean,
}

-- What a player has after a match was counted, and the titles it earned them.
export type Totals = {
	coins: number,
	xp: number,
	matchesPlayed: number,
	newTitles: { string },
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
end

-- Gives the player every title whose milestone they have reached (when the data loads, in case a milestone was
-- lowered since they last played). Returns the new ones.
function PlayerProfile.unlockTitles(data: Data): { string }
	return Cosmetics.unlockTitles(data.locker, data)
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

-- Counts a finished match, with what it paid. Returns the titles it earned (their wins and knock-offs went up).
function PlayerProfile.recordMatch(data: Data, result: MatchResult): { string }
	data.matchesPlayed += 1
	if result.won then
		data.wins += 1
	end
	data.knockOffs += whole(result.knockOffs)
	data.coins += whole(result.coins)
	data.xp += whole(result.xp)
	data.lastMatchDay = whole(result.day)
	return PlayerProfile.unlockTitles(data)
end

-- What the player has now, after a match was counted, with the titles it earned them.
function PlayerProfile.totals(data: Data, newTitles: { string }?): Totals
	return { coins = data.coins, xp = data.xp, matchesPlayed = data.matchesPlayed, newTitles = newTitles or {} }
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
