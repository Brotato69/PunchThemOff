--!strict

-- A player's saved data, and the rules for changing it (as in Bombastic). Plain tables and numbers, so every rule can
-- be tested. The server (PlayerData) loads and saves it with ProfileStore; the player's own screen gets a copy of what
-- it may show (`view`).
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
	-- The player's switches in the settings window: whether the camera shakes and zooms on a hit, and whether the
	-- music and the sound effects play. All on for a new player.
	screenShake: boolean,
	music: boolean,
	soundEffects: boolean,
}

-- What the player's own screen sees of their data.
export type View = {
	tutorialDone: boolean,
	wins: number,
	knockOffs: number,
	matchesPlayed: number,
	parkBest: number,
	screenShake: boolean,
	music: boolean,
	soundEffects: boolean,
}

-- The switches in the settings window, as the screen names them when it asks the server to remember one.
export type Setting = "ScreenShake" | "Music" | "SoundEffects"

-- How one match went for a player.
export type MatchResult = {
	won: boolean,
	knockOffs: number,
}

local COUNTERS = { "wins", "knockOffs", "matchesPlayed", "parkBest" }

function PlayerProfile.new(): Data
	return {
		tutorialDone = false,
		wins = 0,
		knockOffs = 0,
		matchesPlayed = 0,
		parkBest = 0,
		screenShake = true,
		music = true,
		soundEffects = true,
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
end

function PlayerProfile.view(data: Data): View
	return {
		tutorialDone = data.tutorialDone,
		wins = data.wins,
		knockOffs = data.knockOffs,
		matchesPlayed = data.matchesPlayed,
		parkBest = data.parkBest,
		screenShake = data.screenShake,
		music = data.music,
		soundEffects = data.soundEffects,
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

-- Counts a finished match.
function PlayerProfile.recordMatch(data: Data, result: MatchResult)
	data.matchesPlayed += 1
	if result.won then
		data.wins += 1
	end
	data.knockOffs += math.max(0, math.floor(result.knockOffs))
end

-- Counts a finished round of Punch Park. Returns whether it beat the player's best score.
function PlayerProfile.recordParkScore(data: Data, score: number): boolean
	local points = math.max(0, math.floor(score))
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
