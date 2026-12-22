--!strict

-- The Battle Pass rules (stage 9). XP from matches and quests fills the tiers of a season (Config.pass), and each
-- tier's reward is given the moment the tier is reached, with no claim button: the free track's to everyone, the premium
-- track's only to players who own that season's premium pass. Buying premium gives its tier-1 reward at once, and
-- buying it late gives every premium reward for the tiers already reached. A reward the player already has turns into
-- coins. Nothing is ever given twice: the pass remembers the highest tier given on each track. At the last tier XP
-- stops counting, and a new season starts again at tier 0. It works on the "pass" part of a player's saved data, so
-- every rule can be tested.
local Catalogue = require(script.Parent.Catalogue)
local Config = require(script.Parent.Parent.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local Seasons = require(script.Parent.Seasons)

-- The pass part of a player's saved data.
export type PassData = {
	-- The season this progress is for (Seasons.numberAt), and when it started (Seasons.startsAt; 0 for season 0). A
	-- season is known by both: if the first season's date is moved before launch, progress made under the old dates
	-- (while testing the published game) does not carry over into a season that has the same number.
	season: number,
	startsAt: number,
	-- The XP earned for the pass in that season. It stops at the last tier.
	xp: number,
	-- Whether the player owns that season's premium pass.
	premium: boolean,
	-- The highest tier whose reward was given, on the free and on the premium track.
	freeGiven: number,
	premiumGiven: number,
	-- The tier the player had when they last looked at the pass (for the Battle Pass button's dot).
	seenTier: number,
}

-- A reward that was given: the track and tier it is on, its item (nil for a coin tier), and the coins given (a coin
-- tier's coins, or what an item the player already had turned into; 0 for a new item).
export type Given = {
	track: Seasons.Track,
	tier: number,
	item: string?,
	coins: number,
}

local BattlePass = {}

-- When a season started, as the pass remembers it (0 for season 0, before the first).
local function startOf(season: number): number
	return if season > 0 then Seasons.startsAt(season) else 0
end

function BattlePass.new(season: number): PassData
	return {
		season = season,
		startsAt = startOf(season),
		xp = 0,
		premium = false,
		freeGiven = 0,
		premiumGiven = 0,
		seenTier = 0,
	}
end

-- Whether the pass is for `season` as it is dated now.
local function isFor(pass: PassData, season: number): boolean
	return pass.season == season and pass.startsAt == startOf(season)
end

-- The most XP a season's pass holds: the XP of the last tier.
function BattlePass.maxXp(): number
	return Config.pass.tiers * Config.pass.tierXp
end

local function whole(value: unknown): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return math.floor(value)
end

-- Makes loaded pass data safe to use: anything missing or of the wrong kind starts again, and every number is a whole
-- number within the pass.
function BattlePass.repair(raw: unknown): PassData
	if typeof(raw) ~= "table" then
		return BattlePass.new(0)
	end
	local given = raw :: any
	local tiers = Config.pass.tiers
	local season = whole(given.season)
	return {
		season = season,
		-- (Data from before the pass remembered this is taken to be for the season as it is dated now.)
		startsAt = if given.startsAt == nil then startOf(season) else whole(given.startsAt),
		xp = math.min(whole(given.xp), BattlePass.maxXp()),
		premium = given.premium == true,
		freeGiven = math.min(whole(given.freeGiven), tiers),
		premiumGiven = math.min(whole(given.premiumGiven), tiers),
		seenTier = math.min(whole(given.seenTier), tiers),
	}
end

-- Starts the pass of a new season (at tier 0, without premium) if `season` is not the one the data is for. Returns
-- whether it did.
function BattlePass.refresh(pass: PassData, season: number): boolean
	if isFor(pass, season) then
		return false
	end
	local fresh = BattlePass.new(season)
	pass.season = fresh.season
	pass.startsAt = fresh.startsAt
	pass.xp = fresh.xp
	pass.premium = fresh.premium
	pass.freeGiven = fresh.freeGiven
	pass.premiumGiven = fresh.premiumGiven
	pass.seenTier = fresh.seenTier
	return true
end

-- The player's pass as it stands in `season`: their progress if it is for that season, else a fresh pass (a new season
-- began after their data was last brought up to date). For the screen, which can see a season start before the server
-- has updated the data. It never changes `pass`.
function BattlePass.current(pass: PassData, season: number): PassData
	return if isFor(pass, season) then pass else BattlePass.new(season)
end

-- The tier an amount of pass XP reaches (0 before the first).
function BattlePass.tierOf(xp: number): number
	return math.clamp(whole(xp) // Config.pass.tierXp, 0, Config.pass.tiers)
end

-- How far into the next tier an amount of pass XP is, and how much XP that tier takes. At the last tier the bar is full.
function BattlePass.intoTier(xp: number): (number, number)
	local tierXp = Config.pass.tierXp
	if BattlePass.tierOf(xp) >= Config.pass.tiers then
		return tierXp, tierXp
	end
	return whole(xp) % tierXp, tierXp
end

-- Adds XP to the pass, up to the last tier. Returns how much of it counted.
function BattlePass.addXp(pass: PassData, xp: number): number
	local before = pass.xp
	pass.xp = math.min(BattlePass.maxXp(), before + whole(xp))
	return pass.xp - before
end

-- What a tier gives on a track: its item, or else coins.
function BattlePass.reward(season: Seasons.Season, track: Seasons.Track, tier: number): (string?, number)
	local items = if track == "Free" then season.free else season.premium
	local item = items[tier]
	if item ~= nil and Catalogue.item(item) ~= nil then
		return item, 0
	end
	return nil, if track == "Free" then Config.pass.freeCoins else Config.pass.premiumCoins
end

-- The coins an item the player already has turns into.
function BattlePass.duplicateCoins(id: string): number
	local item = Catalogue.item(id)
	return if item ~= nil then math.floor(Catalogue.worth(item) * Config.shop.duplicateShare) else 0
end

-- The highest premium tier whose reward is due: the tier reached, and tier 1 (the instant reward) as soon as the player
-- owns premium. 0 without premium.
local function premiumDue(pass: PassData): number
	return if pass.premium then math.max(1, BattlePass.tierOf(pass.xp)) else 0
end

-- Gives the player every reward that is due and was not given yet: items into their locker (new in it), coins to their
-- coins. Returns what was given, tier by tier.
function BattlePass.giveDue(pass: PassData, season: Seasons.Season, wallet: Cosmetics.Wallet): { Given }
	local given: { Given } = {}
	local function give(track: Seasons.Track, tier: number)
		local item, coins = BattlePass.reward(season, track, tier)
		if item ~= nil and not Cosmetics.grant(wallet.locker, item) then
			coins = BattlePass.duplicateCoins(item)
		end
		wallet.coins += coins
		table.insert(given, { track = track, tier = tier, item = item, coins = coins })
	end
	local freeDue = BattlePass.tierOf(pass.xp)
	local premiumTo = premiumDue(pass)
	for tier = 1, math.max(freeDue, premiumTo) do
		if tier > pass.freeGiven and tier <= freeDue then
			give("Free", tier)
		end
		if tier > pass.premiumGiven and tier <= premiumTo then
			give("Premium", tier)
		end
	end
	pass.freeGiven = math.max(pass.freeGiven, freeDue)
	pass.premiumGiven = math.max(pass.premiumGiven, premiumTo)
	return given
end

-- The player bought this season's premium pass. Returns false if they already had it. (Give the rewards that are now
-- due with `giveDue`.)
function BattlePass.unlockPremium(pass: PassData): boolean
	if pass.premium then
		return false
	end
	pass.premium = true
	return true
end

-- Whether the player reached a tier since they last looked at the pass.
function BattlePass.hasNew(pass: PassData): boolean
	return BattlePass.tierOf(pass.xp) > pass.seenTier
end

-- The player looked at the pass. Returns whether that changed anything.
function BattlePass.markSeen(pass: PassData): boolean
	local tier = BattlePass.tierOf(pass.xp)
	if pass.seenTier == tier then
		return false
	end
	pass.seenTier = tier
	return true
end

return BattlePass
