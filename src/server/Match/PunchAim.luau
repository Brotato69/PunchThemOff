--!strict

-- Works out how each punch goes out: from where, which way and how high, from what the server sees of its player. The
-- player's screen only says that punch was pressed.
--
-- That is harder than it sounds. A player's own computer moves their body, and the server sees that movement 0.15 to
-- 0.3 seconds late, while the press arrives almost at once (measured in Studio on 23 Dec 2026). So when a press
-- arrives, a runner is still seen about 3 studs back, and someone who just turned still faces the old way. On their own
-- screen a player stops dead when they press. So the server works in two steps:
--
-- 1. At the press, the glove goes out at once. A runner's goes out from where they are by now: which way they steer is
--    not late, so the server knows how they went on. It takes the least they can have covered, so running never gives
--    anybody extra reach. The same goes for somebody who has only just set off and is still seen standing: a player walks
--    at full speed from the first step. Nobody gets further than what stands in their way.
--    It goes the way the player faces by now, which the server works out from the steering too (see
--    Turning); while they turn it cannot be sure to the degree, so a body only counts once the glove touches it whichever
--    of those ways it went. Only when nobody can say which way they face, the glove waits, so it never goes the wrong
--    way.
-- 2. As soon as the server has seen where the body came to a stop (or after Config.glove.settleSeconds), the glove's
--    whole way out is followed again from there (see Punches.aim). For somebody who stood still, nothing changes.
--
-- Three things do arrive almost at once: that a player jumped, that they landed, and which way they steer. A jump goes up
-- and down in a known way, so the height of the glove is worked out from the moment of the jump, instead of from the late
-- body. The glove goes up and down with the body, as every screen draws it.
--
-- Not every jump is as high as the next, though. On a slow screen (24 frames a second) Roblox pushes most running jumps
-- for one to three frames too long: those go 9.5, 11.5 or 14 studs up instead of 7.2, and last up to 0.79 seconds instead
-- of 0.54 (measured on 23 Dec 2026). The server is not told that, but as soon as it sees the body go up, it can tell from
-- how high that is and how fast it still goes how high it will get.
--
-- Plain numbers and positions on the time it is given, so every rule can be tested. PunchService feeds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Punches = require(script.Parent.Punches)
local Turning = require(script.Parent.Turning)

-- Since when a body is in the air, and how fast a jump goes up at first, in studs per second. (Whether they jumped or
-- walked off an edge is not said: the server sees that a moment later.)
export type Air = { since: number, speed: number }

-- What the server sees of a player at one moment.
export type Sighting = {
	-- Where the middle of their body is, the way it faces (flat), and where it holds its glove.
	position: Vector3,
	facing: Vector3,
	held: Vector3,
	-- How fast it moves along the ground and goes up (studs per second; below 0 it comes down), and how fast it turns
	-- (radians per second).
	speed: number,
	rising: number,
	turning: number,
	-- The way the player steers, whether they are in the air, and what keeps their body from turning as they steer: these
	-- are not late.
	steering: Vector3,
	air: Air?,
	hold: Turning.Hold,
}

export type PunchAim = {
	-- What the server sees of the player with this id right now. Once every step of the server, and again at a press.
	see: (id: number, now: number, sighting: Sighting) -> (),
	-- This player's punch starts now. Returns how their glove goes out, or nil if it has to wait: `look` says when.
	pressed: (id: number, now: number) -> Punches.Aim?,
	-- Whether their punch turns out to go out in another way than was said before. Returns that way, or nil if nothing
	-- changes. Once every step, after `see`. `hasHit`: the punch has hit somebody already.
	look: (id: number, now: number, hasHit: boolean) -> Punches.Aim?,
	-- The player got a new body, or was put somewhere else: what was seen of them before says nothing about it.
	startOver: (id: number) -> (),
	-- Forgets a player (they left).
	forget: (id: number) -> (),
}

type Seen = { at: number, position: Vector3 }

-- One jump (or fall), as the server hears of it and sees it.
type Flight = {
	air: Air,
	-- How high the middle of the body was when it stood, the highest it was seen since then, and the highest it will get
	-- by what is seen of it.
	standing: number,
	top: number,
	highest: number,
	-- Whether they did not jump, but fell off an edge: the server saw them go down without going up first.
	fell: boolean,
	-- When the server heard that they landed.
	landedAt: number?,
}

type Punch = {
	at: number,
	-- Where the body was seen at the press, and everywhere it was seen from then on.
	from: Vector3,
	trail: { Seen },
	-- Nothing is known yet about the way the glove goes; and whether it is only known roughly.
	waiting: boolean,
	unsure: boolean,
	-- The player steered a moment ago, so their body may still have to move; and whether it has been seen moving.
	expecting: boolean,
	moved: boolean,
	-- What the glove is aimed by now: the place where the body comes to a stop, and the way it faces.
	place: Vector3,
	direction: Vector3,
	-- How fast the body ran at the press, and which way (zero if it did not). In the air it slides on a little.
	velocity: Vector3,
	-- How often it was aimed anew.
	aims: number,
	-- The jump (or fall) the player was in when they pressed, or had just landed from: the server still sees them
	-- somewhere on the way. Nil for anyone else: their body is as high as it is seen.
	flight: Flight?,
}

-- Told for a player (their id) whose body goes this way from here: how far it gets, until something stands in its way.
export type CanGo = (id: number, from: Vector3, way: Vector3) -> Vector3

-- A stretch of time in which the player steered one way: up to `at`, and from the look before that. (Steering does not
-- count while something keeps their body in place.)
type Steer = { from: number, at: number, way: Vector3 }

type Body = {
	latest: Sighting,
	latestAt: number,
	-- How they steered over the last moment, oldest first.
	steers: { Steer },
	-- Which way they face by now.
	turning: Turning.Turning,
	-- How high the middle of the body is when it stands: as it was last seen well after any jump.
	standing: number,
	-- The jump (or fall) it is in, or has just landed from.
	flight: Flight?,
	punch: Punch?,
}

local PunchAim = {}

-- The server sees a body at most about this much late, in seconds, while a player just runs, turns and jumps. Somebody
-- who has stood still for long is seen setting off later: at most this much.
local LATE_SECONDS = 0.25
local MOST_LATE_SECONDS = 0.5
-- And at least this much late: a runner has gone on for this long since what the server sees. (0.17 to 0.21 seconds at 60
-- frames a second and 0.20 to 0.30 at 24, in 113 of 114 punches.)
local LEAST_LATE_SECONDS = 0.17
-- A player who does not steer for less than this, in seconds, only changes keys: that is no pause.
local PAUSE_SECONDS = 0.05
-- On the ground a body stops dead at the press. In the air it slows down evenly and stands still after this many seconds
-- (0.86 studs further, for a runner), or as soon as it lands.
local SLIDE_SECONDS = 0.108
-- A body slower than this (studs and radians per second) has come to a stop, give or take a tenth of a stud.
local STOPPED_SPEED = 5
local STOPPED_TURNING = 1
-- When it is not known how a body turns: one that turns faster than this, in radians per second, or a player who steered
-- this much another way than their body is seen facing, in radians, may be facing somewhere else by now.
local TURNING = math.rad(90)
local STEERS_ELSEWHERE = math.rad(15)
-- A glove is aimed anew only for a difference of at least this many studs, or this much turning, in radians.
local PLACE_STUDS = 0.25
local FACING = math.rad(2)
-- How often one punch may be aimed anew: once when the body has stopped, and once more for its very last movement.
local MOST_AIMS = 2
-- Once the glove has hit somebody it still goes out anew, but at most this much to the side, in radians: one punch never
-- hits people on two sides.
local MOST_TURN_AFTER_HIT = math.rad(30)
-- A jump that gets this many studs higher than it should was pushed for longer than usual.
local HIGHER_STUDS = 0.5
-- A body that has come down to where it jumped from has landed, though word of that takes a moment. One that must be
-- further down than this by now, in studs (0.1 seconds later), jumped off an edge and falls on.
local LANDING_STUDS = 6
-- A body that is seen this many studs below where it stood, and never went up, did not jump but fell. (After a landing a
-- body dips 0.4 studs at most.)
local FALLEN_STUDS = 1

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- The angle between two directions, in radians.
local function angleBetween(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))
end

-- Turned round the upright axis by this many radians.
local function turned(vector: Vector3, angle: number): Vector3
	return CFrame.fromAxisAngle(Vector3.yAxis, angle) * vector
end

-- How far somebody who steered like this went from `since` on, at `speed` studs per second.
local function covered(steers: { Steer }, since: number, speed: number): Vector3
	local way = Vector3.zero
	for _, steer in steers do
		way += steer.way.Unit * speed * math.max(steer.at - math.max(steer.from, since), 0)
	end
	return way
end

-- Whether somebody who steered like this did so after `since`.
local function steeredAfter(steers: { Steer }, since: number): boolean
	return #steers > 0 and steers[#steers].at >= since
end

-- How far somebody who is seen standing still has gone by now, at `speed` studs per second: everything they steered since
-- the pause that the server sees. Nil when there was none: they have steered for so long that something must hold them.
local function wentUnseen(steers: { Steer }, now: number, speed: number): Vector3?
	local way = Vector3.zero
	local from = now
	for index = #steers, 1, -1 do
		local steer = steers[index]
		if from - steer.at > PAUSE_SECONDS and steer.at <= now - LEAST_LATE_SECONDS then
			return way
		end
		way += steer.way.Unit * speed * (steer.at - steer.from)
		from = steer.from
	end
	return if from > now - MOST_LATE_SECONDS then way else nil
end

-- `gravity`: how fast falling bodies speed up, in studs per second per second. `walkSpeed`: how fast a player walks, in
-- studs per second. Nobody is counted as faster: how fast a body goes is what its player's own computer says. `canGo`:
-- see CanGo (nil: nothing ever stands in anybody's way).
function PunchAim.new(glove: Config.GloveSettings, gravity: number, walkSpeed: number, canGo: CanGo?): PunchAim
	local bodies: { [number]: Body } = {}
	-- Whether each player's body turns as they steer (see Turning), from the body they had before.
	local follows: { [number]: boolean? } = {}

	-- Where the body was seen at time `at`: in a straight line between two sightings.
	local function placeAt(trail: { Seen }, at: number): Vector3
		for index = #trail, 1, -1 do
			local before = trail[index]
			if before.at <= at then
				local after = trail[index + 1]
				if after == nil then
					return before.position
				end
				return before.position:Lerp(after.position, (at - before.at) / (after.at - before.at))
			end
		end
		return trail[1].position
	end

	-- No glove goes out from further than `settleStuds` away from where the server saw its player at the press.
	local function within(from: Vector3, place: Vector3): Vector3
		local moved = flat(place - from)
		if moved.Magnitude <= glove.settleStuds then
			return place
		end
		return from + moved.Unit * glove.settleStuds + Vector3.yAxis * (place.Y - from.Y)
	end

	-- For how long a jump was pushed, in seconds. While it is, the body goes up at full speed, so how much higher it gets
	-- than usual tells.
	local function pushedFor(flight: Flight): number
		local speed = flight.air.speed
		local higher = flight.highest - flight.standing - speed * speed / (2 * gravity)
		return if speed > 0 and higher >= HIGHER_STUDS then higher / speed else 0
	end

	-- When a jump comes down again: as the server heard, or else as it should. Never for somebody who fell off an edge.
	local function landsAt(flight: Flight): number
		local landedAt, speed = flight.landedAt, flight.air.speed
		if landedAt ~= nil then
			return landedAt
		elseif flight.fell then
			return math.huge
		end
		local pushed = pushedFor(flight)
		return flight.air.since + pushed + (speed + math.sqrt(speed * speed + 2 * gravity * speed * pushed)) / gravity
	end

	-- How high the middle of the body is at time `at`, when it is seen at the height of `place`.
	local function heightAt(punch: Punch, at: number, place: Vector3): number
		local flight = punch.flight
		if flight == nil then
			return place.Y
		end
		local standing, landedAt = flight.standing, flight.landedAt
		local speed, seconds = flight.air.speed, at - flight.air.since
		if seconds <= 0 or (landedAt ~= nil and at >= landedAt) then
			return standing
		elseif flight.fell then
			return standing - gravity * seconds * seconds / 2
		end
		local free = math.max(seconds - pushedFor(flight), 0)
		local height = speed * seconds - gravity * free * free / 2
		return standing + if height < 0 and height > -LANDING_STUDS then 0 else height
	end

	-- How far the body has slid on in the air, `elapsed` seconds after the press.
	local function slidBy(punch: Punch, elapsed: number): Vector3
		local flight = punch.flight
		if flight == nil then
			return Vector3.zero
		end
		local seconds = math.clamp(math.min(elapsed, landsAt(flight) - punch.at), 0, SLIDE_SECONDS)
		return punch.velocity * (seconds - seconds * seconds / (2 * SLIDE_SECONDS))
	end

	-- The way out of a glove held as `sighting` shows, by a body that is where `placeOf` says at each moment. The body
	-- faces `facing` by now (the glove went round with it), give or take `doubt` radians.
	local function aimFrom(
		punch: Punch,
		sighting: Sighting,
		placeOf: (at: number) -> Vector3,
		facing: Vector3,
		doubt: number
	): Punches.Aim
		local seen = sighting.facing
		local round = math.atan2(seen.Z * facing.X - seen.X * facing.Z, seen:Dot(facing))
		local function way(angle: number): Punches.Aim
			local offset = turned(sighting.held - sighting.position, round + angle)
			return {
				direction = if angle == 0 then facing else turned(facing, angle),
				heldAt = function(elapsed: number): Vector3
					local at = punch.at + elapsed
					local place = within(punch.from, placeOf(at))
					return Vector3.new(place.X, heightAt(punch, at, place), place.Z) + offset
				end,
				others = nil,
			}
		end
		local aim = way(0)
		if doubt >= FACING then
			aim.others = { way(-doubt), way(doubt) }
		end
		return aim
	end

	-- The way a player faces by now, and how far off that may be either way, in radians. Nil when nobody can say.
	local function facingOf(body: Body): (Vector3?, number)
		local seen = body.latest
		local facing, doubt = body.turning.facing()
		if facing ~= nil then
			return facing, doubt
		elseif seen.turning > TURNING then
			return nil, 0
		end
		for _, steer in body.steers do
			if steer.at >= body.latestAt - LATE_SECONDS and angleBetween(steer.way, seen.facing) > STEERS_ELSEWHERE then
				return nil, 0
			end
		end
		return seen.facing, 0
	end

	return {
		see = function(id: number, now: number, sighting: Sighting)
			local body = bodies[id]
			if body == nil then
				body = {
					latest = sighting,
					latestAt = -math.huge,
					steers = {},
					turning = Turning.new(follows[id]),
					standing = sighting.position.Y,
					flight = nil,
					punch = nil,
				}
				bodies[id] = body
			end
			local before = body.latestAt
			body.latest, body.latestAt = sighting, now
			body.turning.see(now, sighting.facing, sighting.steering, sighting.hold)

			local air, punch, flight = sighting.air, body.punch, body.flight
			if air ~= nil and (flight == nil or flight.air.since ~= air.since) then
				local standing = body.standing
				flight = {
					air = air,
					standing = standing,
					top = standing,
					highest = standing,
					fell = false,
					landedAt = nil,
				}
				if punch ~= nil then
					-- They jumped just before they pressed: word of it came in a moment after the press.
					punch.flight = flight
				end
			end
			if flight ~= nil then
				local height, rising = sighting.position.Y, sighting.rising
				-- (Before this, the server may still see them come down from the jump before this one.)
				if now - flight.air.since >= LATE_SECONDS then
					flight.top = math.max(flight.top, height)
					local wentUp = flight.top - flight.standing >= HIGHER_STUDS
					flight.fell = flight.fell or (not wentUp and height < flight.standing - FALLEN_STUDS)
				end
				flight.highest = if rising > 0
					then math.max(flight.top, height + rising * rising / (2 * gravity))
					else flight.top
				if air == nil then
					local landedAt = flight.landedAt or now
					flight.landedAt = landedAt
					if now - landedAt >= LATE_SECONDS then
						-- By now the server sees them on the ground too.
						flight = nil
					end
				end
			end
			body.flight = flight
			if flight == nil then
				body.standing = sighting.position.Y
			end

			local steers = body.steers
			local way = flat(sighting.steering)
			if way.Magnitude > 0.1 and sighting.hold == "Free" then
				table.insert(steers, { from = before, at = now, way = way })
			end
			while #steers > 0 and steers[1].at < now - MOST_LATE_SECONDS do
				table.remove(steers, 1)
			end

			if punch ~= nil then
				table.insert(punch.trail, { at = now, position = sighting.position })
			end
		end,
		pressed = function(id: number, now: number): Punches.Aim?
			local body = bodies[id]
			if body == nil then
				return nil
			end
			local seen, steers = body.latest, body.steers
			local facing, doubt = facingOf(body)
			-- How far a runner has come since the moment the server sees them in: they went on for as long as they steered.
			local steered = steeredAfter(steers, now - LATE_SECONDS)
			local velocity, ahead = Vector3.zero, Vector3.zero
			if seen.speed >= STOPPED_SPEED then
				if steered then
					local speed = math.min(seen.speed, walkSpeed)
					velocity = steers[#steers].way.Unit * speed
					ahead = covered(steers, now - LEAST_LATE_SECONDS, speed)
				end
			elseif body.flight == nil then
				-- (In the air nobody sets off at full speed.)
				ahead = wentUnseen(steers, now, walkSpeed) or Vector3.zero
			end
			local onTheWay = ahead.Magnitude > 0 or velocity.Magnitude > 0
			if canGo ~= nil and ahead.Magnitude > 0 then
				ahead = canGo(id, seen.position, ahead)
			end
			local punch: Punch = {
				at = now,
				from = seen.position,
				trail = { { at = now, position = seen.position } },
				waiting = facing == nil,
				unsure = doubt >= FACING,
				expecting = steered or onTheWay,
				moved = seen.speed >= STOPPED_SPEED or seen.turning >= STOPPED_TURNING,
				place = seen.position,
				direction = facing or seen.facing,
				velocity = velocity,
				aims = 0,
				flight = body.flight,
			}
			body.punch = punch
			if facing == nil then
				return nil
			elseif not onTheWay then
				return aimFrom(punch, seen, function(at: number): Vector3
					return placeAt(punch.trail, at)
				end, facing, doubt)
			end
			punch.place = seen.position + ahead + slidBy(punch, math.huge)
			return aimFrom(punch, seen, function(at: number): Vector3
				return punch.from + ahead + slidBy(punch, at - punch.at)
			end, facing, doubt)
		end,
		look = function(id: number, now: number, hasHit: boolean): Punches.Aim?
			local body = bodies[id]
			local punch = if body ~= nil then body.punch else nil
			if punch == nil then
				return nil
			end
			local seen = body.latest
			local stopped = seen.speed < STOPPED_SPEED and seen.turning < STOPPED_TURNING
			punch.moved = punch.moved or not stopped
			if now - punch.at >= glove.settleSeconds then
				-- Time is up: this is the last look.
				body.punch = nil
				if punch.expecting and not punch.moved and not punch.waiting then
					-- They were not even seen setting off: what was worked out says more than what is seen.
					return nil
				end
			elseif not stopped or (punch.expecting and not punch.moved) then
				-- Still on the way, or not even seen setting off yet.
				return nil
			end

			local away = angleBetween(seen.facing, punch.direction)
			if not punch.waiting then
				local moved = flat(seen.position - punch.place).Magnitude
				local same = moved < PLACE_STUDS and away < FACING and not punch.unsure
				if same or punch.aims >= MOST_AIMS or (hasHit and away > MOST_TURN_AFTER_HIT) then
					return nil
				end
			end
			punch.waiting = false
			punch.unsure = false
			punch.aims += 1
			punch.place = seen.position
			punch.direction = seen.facing
			return aimFrom(punch, seen, function(at: number): Vector3
				return seen.position - slidBy(punch, math.huge) + slidBy(punch, at - punch.at)
			end, seen.facing, 0)
		end,
		startOver = function(id: number)
			local body = bodies[id]
			if body ~= nil then
				follows[id] = body.turning.follows()
				bodies[id] = nil
			end
		end,
		forget = function(id: number)
			bodies[id] = nil
			follows[id] = nil
		end,
	}
end

return PunchAim
