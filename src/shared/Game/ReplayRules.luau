--!strict

-- The rules of the knockout replay, as plain numbers, so every one can be tested: which moments of a recording the film
-- shows, whether a recording is good enough to show, and how fast the film runs at every moment.
--
-- Three clocks: a recorded time is when something was seen (os.clock()), a moment is how long after the hit the film shows
-- it, without what it leaves out (below 0 is before the hit), and the film is so many seconds under way for the player who
-- watches it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)

type Settings = Config.KnockoutReplaySettings

local ReplayRules = {}

-- A punch, as this screen heard of it: when, where the middle of the body it hit was, which way it went, and how much
-- damage that player had after it.
export type Blow = { at: number, place: Vector3, way: Vector3, damage: number }

-- Where the film goes on after the hit: the first recorded time at which the body really flies, and which moment that is.
export type Takeoff = { at: number, moment: number }

-- A recording, as the film would show it: when each of the two players was seen, oldest first, and which of those recorded
-- times the film shows at the hit (see ReplayFilm).
export type Recording = {
	victim: { number },
	metAt: number,
	puncher: { number },
	punchedAt: number,
	takeoff: Takeoff,
	-- When the player was in the water (nil: that was not seen), how far from there the server says they went in, and how
	-- far they flew.
	landedAt: number?,
	landingGap: number,
	flown: number,
}

-- When everything happens in a film, in seconds from its start. It begins `leadIn` seconds before the hit, and the player
-- is in the water `flight` seconds after it (moments, see above).
export type Plan = {
	leadIn: number,
	flight: number,
	-- The stripes are out of the way and the film starts to run.
	opensAt: number,
	hitAt: number,
	fliesAt: number,
	landsAt: number,
	total: number,
}

-- Finds where the film goes on after the hit. `times` and `places` are when the body was seen and where.
--
-- On a screen a body that was hit does not fly on at once: it first pops away from the glove, and then hangs still until
-- Roblox's picture of the real flight gets there (see HitPop). A body that was drawn too far from where it was hit does
-- not even pop: it stays on the wrong side of that place for a while. The film leaves all of that out. In between, it
-- draws a line from where the body was hit to where it is first seen to fly, as fast as it flies from there on: a punch
-- throws it sideways just as fast all the way.
function ReplayRules.takeoff(times: { number }, places: { Vector3 }, blow: Blow, settings: Settings): Takeoff
	local function away(index: number): number
		return (places[index] - blow.place):Dot(blow.way)
	end
	-- Until when it does not fly yet.
	local waits = blow.at + Config.effects.popSeconds
	for first = 1, #times - 1 do
		local since = times[first] - blow.at
		if since > settings.hangWithin then
			break
		elseif since < 0 then
			continue
		end
		local last = first
		while last < #times do
			local seconds = times[last + 1] - times[last]
			if (places[last + 1] - places[last]).Magnitude >= settings.hangSpeed * seconds then
				break
			end
			last += 1
		end
		if times[last] - times[first] >= settings.hangSeconds then
			waits = times[last]
			break
		end
	end
	for index, time in times do
		if time > waits and time - blow.at <= settings.flightWithin and away(index) < 0 then
			waits = time
		end
	end

	for index, at in times do
		if at <= waits then
			continue
		end
		local later = index
		while later < #times and times[later] - at < settings.smoothSeconds do
			later += 1
		end
		local speed = (away(later) - away(index)) / math.max(times[later] - at, 1e-3)
		-- (Never later than it was, because something may be in their way, and never faster than the punch threw them.)
		local moment = at - blow.at
		if speed > settings.hangSpeed then
			local throw = KnockRules.impulse(blow.way, blow.damage, Config.knockback).Magnitude
			local soonest = (places[index] - blow.place).Magnitude / throw
			moment = math.min(moment, math.max(away(index) / speed, soonest))
		end
		return { at = at, moment = moment }
	end
	return { at = waits, moment = waits - blow.at }
end

-- The moment (see above) of a recorded time at which the body flew.
function ReplayRules.momentOf(time: number, takeoff: Takeoff): number
	return time - takeoff.at + takeoff.moment
end

-- Which of the recorded times the film shows of the player who was hit (their numbers), and which moments they are.
-- `metAt` is the one it shows at the hit: before it, everything they did, and after it, how they fly. What their screen
-- showed in between is left out: until it heard of the hit they walked on, and then they did not fly yet.
function ReplayRules.shown(times: { number }, metAt: number, takeoff: Takeoff): ({ number }, { number })
	local numbers: { number } = {}
	local moments: { number } = {}
	for index, time in times do
		if time <= metAt then
			table.insert(numbers, index)
			table.insert(moments, time - metAt)
		elseif time >= takeoff.at then
			table.insert(numbers, index)
			table.insert(moments, ReplayRules.momentOf(time, takeoff))
		end
	end
	return numbers, moments
end

-- What is wrong with how one of the two players (`who`) was seen, up to the splash, if anything. `at`: the recorded time
-- the film shows at the hit.
local function gapIn(who: string, times: { number }, at: number, landedAt: number, settings: Settings): string?
	if #times == 0 or at - times[1] < settings.minLeadIn then
		return `the {who} was not seen before the punch`
	elseif times[#times] < landedAt then
		return `the {who} was not seen all the way`
	end
	for index = 2, #times do
		if times[index] <= landedAt and times[index] - times[index - 1] > settings.maxSampleGap then
			return `the {who} was not seen for a while`
		end
	end
	return nil
end

-- What is wrong with a recording, or nil when it can be shown. The film never makes up what was not seen: without the
-- punch, the fall or the water there is none, and the player simply watches the fight, as always.
function ReplayRules.fault(recording: Recording, settings: Settings): string?
	local landedAt = recording.landedAt
	if landedAt == nil then
		return "the splash was not seen"
	elseif
		landedAt < recording.takeoff.at or ReplayRules.momentOf(landedAt, recording.takeoff) < settings.minFlight
	then
		return "the fall was too short"
	elseif recording.landingGap > math.max(settings.maxLandingGap, recording.flown * settings.maxLandingShare) then
		return "the splash was somewhere else"
	end
	return gapIn("player", recording.victim, recording.metAt, landedAt, settings)
		or gapIn("puncher", recording.puncher, recording.punchedAt, landedAt, settings)
end

-- Plans the film of a fall that took `flight` seconds, of which `seen` seconds before the hit were recorded. It never
-- takes longer than `maxPresentation`.
function ReplayRules.plan(seen: number, flight: number, settings: Settings): Plan
	local leadIn = math.clamp(seen, 0, settings.leadIn)
	local opensAt = settings.wipeSeconds / 2
	local hitAt = opensAt + leadIn / settings.leadInSpeed
	local fliesAt = hitAt + settings.holdSeconds
	local longest = settings.maxPresentation - settings.splashSeconds - fliesAt
	local landsAt = fliesAt + math.min(flight / settings.flightSpeed, longest)
	return {
		leadIn = leadIn,
		flight = flight,
		opensAt = opensAt,
		hitAt = hitAt,
		fliesAt = fliesAt,
		landsAt = landsAt,
		total = landsAt + settings.splashSeconds,
	}
end

-- How much of the fall is behind (0 to 1) when `share` of its time in the film is over. `average` is how fast it has to
-- run to fit. A fall that fits runs at one speed. A longer one runs faster in the middle, so that the punch and the
-- splash stay slow.
local function fallen(share: number, average: number, slowest: number): number
	if average <= slowest then
		return share
	end
	local fastest = 2 * average - slowest
	local wave = share / 2 - math.sin(2 * math.pi * share) / (4 * math.pi)
	return (slowest * share + (fastest - slowest) * wave) / average
end

-- Which moment the film shows when it is `elapsed` seconds under way.
function ReplayRules.momentAt(plan: Plan, elapsed: number, settings: Settings): number
	if elapsed <= plan.opensAt then
		return -plan.leadIn
	elseif elapsed < plan.hitAt then
		return -plan.leadIn * (plan.hitAt - elapsed) / (plan.hitAt - plan.opensAt)
	elseif elapsed < plan.fliesAt then
		return (elapsed - plan.hitAt) * settings.holdSpeed
	end
	if elapsed < plan.landsAt then
		local held = (plan.fliesAt - plan.hitAt) * settings.holdSpeed
		local fall, seconds = plan.flight - held, plan.landsAt - plan.fliesAt
		return held + fall * fallen((elapsed - plan.fliesAt) / seconds, fall / seconds, settings.slowestSpeed)
	end
	return plan.flight + (elapsed - plan.landsAt) * settings.splashSpeed
end

-- How much faster than planned the rest of a film has to run to be over in `secondsLeft` seconds, because everyone goes
-- back to the lobby then: 1 when there is time enough, and never more than 3 (that would be a blur: better cut it off).
function ReplayRules.hurry(plan: Plan, elapsed: number, secondsLeft: number): number
	local rest = plan.total - elapsed
	if rest <= secondsLeft then
		return 1
	end
	return math.min(rest / math.max(secondsLeft, 1e-3), 3)
end

-- The two recorded times around `at`, and how far it is from the first to the second (0 to 1). Before the first and
-- after the last time it is that one. `times` are in order, and there is at least one.
function ReplayRules.around(times: { number }, at: number): (number, number, number)
	local last = #times
	if at <= times[1] then
		return 1, 1, 0
	elseif at >= times[last] then
		return last, last, 0
	end
	local low, high = 1, last
	while high - low > 1 do
		local middle = (low + high) // 2
		if times[middle] <= at then
			low = middle
		else
			high = middle
		end
	end
	return low, high, (at - times[low]) / (times[high] - times[low])
end

-- How high the lowest point of a box is.
function ReplayRules.bottom(cframe: CFrame, size: Vector3): number
	return cframe.Position.Y
		- (
				math.abs(cframe.RightVector.Y) * size.X
				+ math.abs(cframe.UpVector.Y) * size.Y
				+ math.abs(cframe.LookVector.Y) * size.Z
			)
			/ 2
end

return ReplayRules
