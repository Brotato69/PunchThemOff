--!strict

-- The numbers behind the weekly wins leaderboard. Every player has one score in an ordered data store, under their user
-- id: the week it is for and their wins in that week, in one whole number (week × 100000 + wins). The store then sorts
-- this week's players by their wins, and a new week starts empty without anything being deleted. Plain arithmetic, so
-- every rule can be tested.
local WeeklyWins = {}

-- One more than the most wins a score can hold in a week.
WeeklyWins.PER_WEEK = 100000

local SECONDS_PER_DAY = 24 * 60 * 60
local SECONDS_PER_HOUR = 60 * 60

-- A row of the board: a player and their wins this week.
export type Row = {
	userId: number,
	wins: number,
}

-- An entry as the ordered data store gives it: the key (a user id) and the score.
export type Entry = {
	key: string,
	value: number,
}

function WeeklyWins.encode(week: number, wins: number): number
	return week * WeeklyWins.PER_WEEK + math.clamp(math.floor(wins), 0, WeeklyWins.PER_WEEK - 1)
end

-- The week a score is for, and the wins it holds.
function WeeklyWins.decode(score: number): (number, number)
	local week = math.floor(score / WeeklyWins.PER_WEEK)
	return week, math.floor(score) - week * WeeklyWins.PER_WEEK
end

-- The score after one more win in `week`, from the score that was stored (nil for a player who never won). A score from
-- an earlier week starts again from one win. A score from a later week (another server whose clock is a moment ahead at
-- Monday midnight) keeps counting in that week, so no win is lost.
function WeeklyWins.afterWin(stored: unknown, week: number): number
	if typeof(stored) == "number" and stored == stored and stored > 0 and stored < math.huge then
		local storedWeek, wins = WeeklyWins.decode(stored)
		if storedWeek >= week then
			return WeeklyWins.encode(storedWeek, wins + 1)
		end
	end
	return WeeklyWins.encode(week, 1)
end

-- The lowest and the highest score of a player with at least one win in `week`, to read only that week's players.
function WeeklyWins.range(week: number): (number, number)
	return WeeklyWins.encode(week, 1), WeeklyWins.encode(week, WeeklyWins.PER_WEEK - 1)
end

-- The board's rows from the store's entries (best first), keeping only real players with wins in `week`.
function WeeklyWins.rows(entries: { Entry }, week: number): { Row }
	local rows: { Row } = {}
	for _, entry in entries do
		local userId = tonumber(entry.key)
		if userId == nil or userId <= 0 or typeof(entry.value) ~= "number" then
			continue
		end
		local entryWeek, wins = WeeklyWins.decode(entry.value)
		if entryWeek == week and wins > 0 then
			table.insert(rows, { userId = userId, wins = wins })
		end
	end
	return rows
end

-- The line under the board's title: how long until the new week starts (Monday 00:00 UTC).
function WeeklyWins.resetText(secondsLeft: number): string
	local left = if secondsLeft == secondsLeft then math.max(0, math.floor(secondsLeft)) else 0
	local days = left // SECONDS_PER_DAY
	local hours = (left % SECONDS_PER_DAY) // SECONDS_PER_HOUR
	local minutes = (left % SECONDS_PER_HOUR) // 60
	if days > 0 then
		return `New week in {days}d {hours}h`
	elseif hours > 0 then
		return `New week in {hours}h {minutes}m`
	end
	return `New week in {math.max(1, minutes)}m`
end

return WeeklyWins
