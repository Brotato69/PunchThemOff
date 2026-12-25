--!strict

-- How the shop's previews move, as plain sums of the seconds since a preview began: the glove turning on its short
-- spring with a punch now and then, a spring going out and back, a hit effect or a comic word bursting again and again,
-- and a splash. A still picture is simply one chosen moment. Looks only: the real punch is in Config.glove.
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Parent.Config)
local PunchRules = require(script.Parent.PunchRules)

-- One moment of a hit effect's burst.
export type Burst = {
	-- Which burst it is (0: the first). Each has its own tilt, and the comic text's next word.
	round: number,
	-- How big the star is: 0 is gone, 1 is full size, and it goes a little over 1 as it bounces in.
	star: number,
	-- How far the ring and the sparks have come (0 to 1), and how much of them there is still to see (1 to 0).
	spread: number,
	left: number,
}

-- One moment of a splash.
export type Splash = {
	round: number,
	-- How many seconds ago the water was hit (for the drops).
	into: number,
	-- How high the column of water stands (0 to 1), how far the ring of foam has spread (0 to 1), and how much of the
	-- foam is left (1 to 0).
	column: number,
	ring: number,
	foam: number,
}

-- Something turning goes round once in this many seconds, starting at this angle (degrees), its best side.
local TURN_SECONDS = 9
local TURN_FROM = 30
-- The glove on its spring, in studs: how far out it stands, how far it bobs, and how far and how often it punches.
local GLOVE_RESTS = 1.05
local GLOVE_BOBS = 0.06
local BOB_SECONDS = 1.6
local GLOVE_PUNCHES = 0.85
local PUNCH_EVERY = 3
-- The first punch comes this long after the preview began, in seconds.
local FIRST_PUNCH = 1.2
-- A spring goes this far in and out, in studs, once in this many seconds.
local SPRING_SHORT = 0.15
local SPRING_LONG = 1.95
local STRETCH_SECONDS = 1.7
-- A burst: how often there is one, and how long it takes to pop in, stays, and shrinks away; and how long its ring and
-- sparks fly. Longer than in a match (Config.effects), where nobody has to look at it closely.
local BURST_EVERY = 1.7
local BURST_IN = 0.16
local BURST_STAYS = 0.95
local BURST_OUT = 0.2
local SPREAD_SECONDS = 0.6
-- A splash: how often there is one, how long its column stands and its ring spreads, and how hard drops fall back
-- (studs a second, each second).
local SPLASH_EVERY = 1.8
local COLUMN_SECONDS = 0.95
local RING_SECONDS = 1.25
local DROP_GRAVITY = 11

local PreviewMotion = {
	-- The moments a still picture shows.
	STILL_BURST = { round = 0, star = 1, spread = 0.9, left = 1 } :: Burst,
	STILL_SPLASH = { round = 0, into = 0.42, column = 1, ring = 0.55, foam = 1 } :: Splash,
	STILL_SPRING = 1.4,
	STILL_TURN = TURN_FROM,
}

-- Which round of something that starts again `every` so many seconds it is, and how far into that round.
local function round(seconds: number, every: number): (number, number)
	local safe = math.max(0, seconds)
	local count = safe // every
	return count, safe - count * every
end

-- From which side something turning is seen, in degrees (0 to 360).
function PreviewMotion.turn(seconds: number): number
	return (TURN_FROM + 360 * seconds / TURN_SECONDS) % 360
end

-- How far out the previewed glove stands on its spring, in studs.
function PreviewMotion.glove(seconds: number): number
	local _, into = round(seconds, PUNCH_EVERY)
	local punch = PunchRules.extension(into - FIRST_PUNCH, Config.glove) / Config.glove.reach
	return GLOVE_RESTS + GLOVE_BOBS * math.sin(2 * math.pi * seconds / BOB_SECONDS) + GLOVE_PUNCHES * punch
end

-- How far the previewed spring stands out, in studs: smoothly out and back.
function PreviewMotion.spring(seconds: number): number
	local out = (1 - math.cos(2 * math.pi * seconds / STRETCH_SECONDS)) / 2
	return SPRING_SHORT + (SPRING_LONG - SPRING_SHORT) * out
end

function PreviewMotion.burst(seconds: number): Burst
	local count, into = round(seconds, BURST_EVERY)
	local star: number
	if into < BURST_IN then
		star = TweenService:GetValue(into / BURST_IN, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	elseif into < BURST_IN + BURST_STAYS then
		star = 1
	else
		star = 1 - math.min(1, (into - BURST_IN - BURST_STAYS) / BURST_OUT) ^ 2
	end
	local flown = math.min(1, into / SPREAD_SECONDS)
	return {
		round = count,
		star = star,
		spread = 1 - (1 - flown) ^ 2,
		left = math.clamp(2 * (1 - flown), 0, 1),
	}
end

-- Which of a comic text set's three words the burst shows: the light one, then the medium one, then the heavy one.
function PreviewMotion.word(burst: Burst): number
	return burst.round % 3 + 1
end

function PreviewMotion.splash(seconds: number): Splash
	local count, into = round(seconds, SPLASH_EVERY)
	local stood = math.min(1, into / COLUMN_SECONDS)
	local spread = math.min(1, into / RING_SECONDS)
	return {
		round = count,
		into = into,
		column = math.sin(math.pi * stood ^ 0.6),
		ring = 1 - (1 - spread) ^ 2,
		foam = 1 - spread ^ 2,
	}
end

-- Where a drop is, `into` seconds after the water was hit, when it was thrown `up` and `out` that fast (studs a second):
-- how far from the middle, and how high above the water. Below 0 it has fallen back in.
function PreviewMotion.drop(into: number, up: number, out: number): (number, number)
	return out * into, up * into - DROP_GRAVITY * into ^ 2 / 2
end

return PreviewMotion
