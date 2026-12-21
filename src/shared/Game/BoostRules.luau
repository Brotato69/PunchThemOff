--!strict

-- The rules of the coin boost (stage 10, adapted from Bombastic's BoostRules): when it is on, adding time, running it
-- down, and how its time is written. Unlike Bombastic's there is no limit to how much time a player can hold. Plain
-- arithmetic, so every rule can be tested.
local BoostRules = {}

local SECONDS_PER_MINUTE = 60
local SECONDS_PER_HOUR = 60 * 60

-- A number of seconds that is safe to count with: not negative, and 0 instead of "not a number" or infinity.
local function clean(seconds: number): number
	return if seconds ~= seconds or seconds == math.huge then 0 else math.max(0, seconds)
end

-- What the coins a match pays are multiplied by: `factor` while there is boost time left, 1 otherwise.
function BoostRules.factor(secondsLeft: number, factor: number): number
	return if clean(secondsLeft) > 0 then factor else 1
end

-- The time left after buying `seconds` more. There is no limit.
function BoostRules.add(secondsLeft: number, seconds: number): number
	return clean(secondsLeft) + clean(seconds)
end

-- The time left after `seconds` of being in the game. It never goes below 0.
function BoostRules.tick(secondsLeft: number, seconds: number): number
	return math.max(0, clean(secondsLeft) - clean(seconds))
end

-- How much time is left, for the badge: 752 -> "12:32", 5400 -> "1:30:00". Rounded up, so it reads 0:00 only once the
-- boost is over.
function BoostRules.timeLeft(seconds: number): string
	local whole = math.ceil(clean(seconds))
	local minutes = (whole % SECONDS_PER_HOUR) // SECONDS_PER_MINUTE
	local rest = whole % SECONDS_PER_MINUTE
	if whole < SECONDS_PER_HOUR then
		return string.format("%d:%02d", minutes, rest)
	end
	return string.format("%d:%02d:%02d", whole // SECONDS_PER_HOUR, minutes, rest)
end

-- How long one boost lasts, for its card: 3600 -> "1 hour", 7200 -> "2 hours", 1800 -> "30 minutes".
function BoostRules.length(seconds: number): string
	local whole = math.floor(clean(seconds))
	if whole >= SECONDS_PER_HOUR and whole % SECONDS_PER_HOUR == 0 then
		local hours = whole // SECONDS_PER_HOUR
		return if hours == 1 then "1 hour" else `{hours} hours`
	end
	local minutes = math.max(1, whole // SECONDS_PER_MINUTE)
	return if minutes == 1 then "1 minute" else `{minutes} minutes`
end

return BoostRules
