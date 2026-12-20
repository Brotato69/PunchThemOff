--!strict

-- Which day and which week a moment falls on, as the game counts them: a day starts at 00:00 UTC (for the first match
-- of the day, Punch Park's daily coins and the daily quests), and a week on Monday at 00:00 UTC (for the weekly
-- leaderboard, the weekly quests and the Battle Pass seasons). A moment is in seconds since 1970, as `os.time()` gives
-- it. Plain arithmetic, so every rule can be tested.
local Calendar = {}

local SECONDS_PER_DAY = 24 * 60 * 60
local DAYS_PER_WEEK = 7
-- 1 January 1970 (day 0) was a Thursday, so day 4 is the first Monday, and week 0 starts there.
local FIRST_MONDAY = 4

-- The number of the day a moment falls on (day 0 is 1 January 1970). It goes up by one at every midnight UTC.
function Calendar.dayOf(unixTime: number): number
	return math.floor(unixTime / SECONDS_PER_DAY)
end

-- The number of the week a moment falls on. It goes up by one every Monday at 00:00 UTC.
function Calendar.weekOf(unixTime: number): number
	return math.floor((Calendar.dayOf(unixTime) - FIRST_MONDAY) / DAYS_PER_WEEK)
end

-- The moment a week starts: its Monday at 00:00 UTC.
function Calendar.weekStartsAt(week: number): number
	return (week * DAYS_PER_WEEK + FIRST_MONDAY) * SECONDS_PER_DAY
end

-- The moment a day starts: 00:00 UTC.
function Calendar.dayStartsAt(day: number): number
	return day * SECONDS_PER_DAY
end

-- The number of the week a date falls on (a date in UTC, such as 2026, 12, 14 for 14 December 2026).
function Calendar.weekOfDate(year: number, month: number, day: number): number
	return Calendar.weekOf(DateTime.fromUniversalTime(year, month, day).UnixTimestamp)
end

return Calendar
