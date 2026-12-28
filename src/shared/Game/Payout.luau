--!strict

-- The coins and XP a fighter earns from one match (adapted from Bombastic's reward rules, with the design's numbers in
-- Config.rewards). Every fighter who took part gets a small fixed amount, more for every 10 seconds alive and every
-- player knocked off, and a bonus for the top three places. XP is the coins from those lines, except that taking part has
-- its own XP; the one-time bonuses, the friend bonus and boosts add coins only. Each line is rounded down on its own, so
-- the pop-up's lines add up to its total. Plain arithmetic, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

-- What decides a fighter's payout.
export type Facts = {
	-- Whether they walked or punched during the fight.
	tookPart: boolean,
	-- How long they were in the fight, from "GO!" until they went out (or the match was decided), in seconds.
	secondsAlive: number,
	-- How many players they knocked off.
	knockOffs: number,
	-- The place they finished in (1 is the winner), and whether they drew (the last ones out, at the same moment).
	place: number,
	drew: boolean,
	-- Whether this is their first match ever, and their first today.
	firstMatch: boolean,
	firstOfDay: boolean,
	-- Whether a friend of theirs is in the same server.
	friend: boolean,
	-- What a coin boost multiplies their coins by (from stage 10). 1, or left out, without a boost.
	boost: number?,
}

export type LineKind =
	"TakingPart"
	| "Alive"
	| "KnockOffs"
	| "Place"
	| "Draw"
	| "FirstMatch"
	| "FirstOfDay"
	| "Boost"
	| "Friend"

-- One line of the pop-up. `count` is the number its words show: the seconds alive, the knock-offs, the place, the
-- boost or the friend bonus's percentage (0 for a line whose words show no number).
export type Line = {
	kind: LineKind,
	count: number,
	coins: number,
}

export type Payout = {
	-- Only the lines that pay something, in the order the pop-up shows them.
	lines: { Line },
	coins: number,
	xp: number,
	-- How the match went for this fighter, for the line at the top of the pop-up (PayoutService adds it).
	summary: { place: number, secondsAlive: number, hitCount: number, knockOffs: number, drew: boolean }?,
}

local Payout = {}

-- In a draw, everyone who drew gets the bonus for this place.
local DRAW_PLACE = 2

local function whole(count: number): number
	return if count ~= count or count == math.huge then 0 else math.max(0, math.floor(count))
end

-- What a match pays a fighter.
function Payout.build(facts: Facts, settings: Config.RewardSettings): Payout
	local lines: { Line } = {}
	local coins = 0
	local xp = 0
	local function add(kind: LineKind, count: number, amount: number, countsForXp: boolean)
		local paid = whole(amount)
		if paid == 0 then
			return
		end
		table.insert(lines, { kind = kind, count = count, coins = paid })
		coins += paid
		if countsForXp then
			xp += paid
		end
	end

	if facts.tookPart then
		add("TakingPart", 0, settings.takingPart, false)
		xp += whole(settings.takingPartXp)
	end
	local seconds = whole(facts.secondsAlive)
	add("Alive", seconds, math.floor(seconds / settings.aliveSeconds) * settings.aliveCoins, true)
	local knockOffs = whole(facts.knockOffs)
	add("KnockOffs", knockOffs, knockOffs * settings.knockOff, true)
	if facts.drew then
		add("Draw", 0, settings.placement[DRAW_PLACE] or 0, true)
	else
		add("Place", facts.place, settings.placement[facts.place] or 0, true)
	end
	add("FirstMatch", 0, if facts.firstMatch then settings.firstMatch else 0, false)
	add("FirstOfDay", 0, if facts.firstOfDay then settings.firstOfDay else 0, false)
	-- A boost multiplies everything above; the friend bonus comes on top of that.
	local boost = facts.boost or 1
	add("Boost", boost, coins * (boost - 1), false)
	local percent = settings.friendBonusPercent
	add("Friend", percent, if facts.friend then coins * percent / 100 else 0, false)

	return { lines = lines, coins = coins, xp = xp }
end

-- "1st", "2nd", "3rd", "4th", ... "11th", "12th", "13th", ... "21st".
function Payout.ordinal(place: number): string
	local lastTwo = place % 100
	if lastTwo >= 11 and lastTwo <= 13 then
		return `{place}th`
	end
	local last = place % 10
	local ending = if last == 1 then "st" elseif last == 2 then "nd" elseif last == 3 then "rd" else "th"
	return `{place}{ending}`
end

-- The words for a line of the pop-up.
function Payout.label(line: Line): string
	local kind = line.kind
	if kind == "TakingPart" then
		return "Taking part"
	elseif kind == "Alive" then
		return `Alive for {line.count} s`
	elseif kind == "KnockOffs" then
		return if line.count == 1 then "1 knock-off" else `{line.count} knock-offs`
	elseif kind == "Place" then
		return `{Payout.ordinal(line.count)} place`
	elseif kind == "Draw" then
		return "Draw"
	elseif kind == "FirstMatch" then
		return "First match ever"
	elseif kind == "FirstOfDay" then
		return "First match today"
	elseif kind == "Boost" then
		return `{line.count}x coin boost`
	end
	return `Friend bonus ({line.count}%)`
end

return Payout
