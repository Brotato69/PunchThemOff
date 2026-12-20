--!strict

-- The Battle Pass seasons (stage 9): when each season runs, and which reward sits on which tier. A season lasts
-- Config.pass.seasonWeeks weeks; season 1 starts on Config.pass.firstSeason and every next season starts right after the
-- one before, on a Monday at 00:00 UTC. Adding a season is one more entry in the list below. A season without an entry
-- (before the owner adds it) has no pass: the Battle Pass window says the next season is coming soon.
--
-- Every tier gives something on both tracks: the item listed for it, or else coins (Config.pass.freeCoins and
-- premiumCoins). The free track gives a cosmetic on every 5th tier and a title on a few others; the premium track gives
-- a cosmetic on every 2nd tier, starting with an instant reward at tier 1, and the season's best item at tier 30.
local Calendar = require(script.Parent.Calendar)
local Config = require(script.Parent.Parent.Config)

export type Track = "Free" | "Premium"

export type Season = {
	-- Its name, shown in the Battle Pass window.
	name: string,
	-- The item on each tier that has one, by tier, on the free and on the premium track.
	free: { [number]: string },
	premium: { [number]: string },
}

local seasons: { Season } = {
	-- Season 1
	{
		name = "Splashdown",
		free = {
			[5] = "glove_coconut",
			[8] = "title_beach",
			[10] = "splash_ink",
			[15] = "hit_thunder",
			[18] = "title_tide",
			[20] = "text_splash",
			[25] = "hit_sunset",
			[28] = "title_splashstar",
			[30] = "glove_tiki",
		},
		premium = {
			[1] = "glove_shark",
			[3] = "spring_seaweed",
			[5] = "spring_shell",
			[7] = "text_ringside",
			[9] = "hit_starfish",
			[11] = "splash_cherry",
			[13] = "splash_gold",
			[15] = "glove_lava",
			[17] = "glove_coral",
			[19] = "glove_jelly",
			[21] = "text_surf",
			[23] = "spring_neon",
			[25] = "text_volcano",
			[27] = "splash_pearl",
			[30] = "glove_kraken",
		},
	},
}

local Seasons = {}

-- The week season 1 starts in (Calendar.weekOf).
local function firstWeek(): number
	local first = Config.pass.firstSeason
	return Calendar.weekOfDate(first.year, first.month, first.day)
end

-- The number of the season a moment falls in (seconds since 1970, as os.time() gives it). 0 before season 1.
function Seasons.numberAt(unixTime: number): number
	local weeks = Calendar.weekOf(unixTime) - firstWeek()
	if weeks < 0 then
		return 0
	end
	return weeks // Config.pass.seasonWeeks + 1
end

-- The moment a season starts (its first Monday at 00:00 UTC), and the moment it ends (when the next one starts).
function Seasons.startsAt(number: number): number
	return Calendar.weekStartsAt(firstWeek() + (number - 1) * Config.pass.seasonWeeks)
end

function Seasons.endsAt(number: number): number
	return Seasons.startsAt(number + 1)
end

-- A season's rewards, or nil if it has none (yet).
function Seasons.get(number: number): Season?
	return seasons[number]
end

-- Where an item is in a season: the track and the tier it sits on. Nil if it is not in that season's pass.
function Seasons.find(number: number, id: string): (Track?, number?)
	local season = seasons[number]
	if season == nil then
		return nil, nil
	end
	for tier, itemId in season.free do
		if itemId == id then
			return "Free", tier
		end
	end
	for tier, itemId in season.premium do
		if itemId == id then
			return "Premium", tier
		end
	end
	return nil, nil
end

-- How many seasons have rewards listed.
function Seasons.count(): number
	return #seasons
end

return Seasons
