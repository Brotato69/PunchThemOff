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
--    anybody extra reach. A player who may be turning is the exception: their glove waits, so it never goes the wrong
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
	-- The way the player steers, and whether they are in the air: these are not late.
	steering: Vector3,
	air: Air?,
}

export type PunchAim = {
	-- What the server sees of the player with this id right now. Once every step of the server, and again at a press.
	see: (id: number, now: number, sighting: Sighting) -> (),
	-- This player's punch starts now. Returns how their glove goes out, or nil if it has to wait: `look` says when.
	pressed: (id: number, now: number) -> Punches.Aim?,
	-- Whether their punch turns out to go out in another way than was said before. Returns that way, or nil if nothing
	-- changes. Once every step, after `see`. `hasHit`: the punch has hit somebody already.
	look: (id: number, now: number, hasHit: boolean) -> Punches.Aim?,
	-- Forgets a player (they left, or got a new body).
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
	-- Nothing is known yet about the way the glove goes.
	waiting: boolean,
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

type Body = {
	latest: Sighting,
	-- When they last steered, and which way, over the last moment.
	steers: { { at: number, way: Vector3 } },
	-- How high the middle of the body is when it stands: as it was last seen well after any jump.
	standing: number,
	-- The jump (or fall) it is in, or has just landed from.
	flight: Flight?,
	punch: Punch?,
}

local PunchAim = {}

-- The server sees a body at most about this much late, in seconds, while a player just runs, turns and jumps.
local LATE_SECONDS = 0.25
-- And at least this much late: a runner has gone on for this long since what the server sees. (0.17 to 0.21 seconds at 60
-- frames a second and 0.20 to 0.30 at 24, in 113 of 114 punches.)
local LEAST_LATE_SECONDS = 0.17
-- On the ground a body stops dead at the press. In the air it slows down evenly and stands still after this many seconds
-- (0.86 studs further, for a runner), or as soon as it lands.
local SLIDE_SECONDS = 0.108
-- A body slower than this (studs and radians per second) has come to a stop, give or take a tenth of a stud.
local STOPPED_SPEED = 5
local STOPPED_TURNING = 1
-- A body that turns faster than this, in radians per second, or a player who steered this much another way than their
-- body is seen facing, in radians, may be facing somewhere else by now.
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

-- `gravity`: how fast falling bodies speed up, in studs per second per second. `walkSpeed`: how fast a player walks, in
-- studs per second. Nobody is counted as faster: how fast a body goes is what its player's own computer says.
function PunchAim.new(glove: Config.GloveSettings, gravity: number, walkSpeed: number): PunchAim
	local bodies: { [number]: Body } = {}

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

	-- The way out of a glove held as `sighting` shows, by a body that is where `placeOf` says at each moment.
	local function aimFrom(punch: Punch, sighting: Sighting, placeOf: (at: number) -> Vector3): Punches.Aim
		local offset = sighting.held - sighting.position
		return {
			direction = sighting.facing,
			heldAt = function(elapsed: number): Vector3
				local at = punch.at + elapsed
				local place = within(punch.from, placeOf(at))
				return Vector3.new(place.X, heightAt(punch, at, place), place.Z) + offset
			end,
		}
	end

	return {
		see = function(id: number, now: number, sighting: Sighting)
			local body = bodies[id]
			if body == nil then
				body = {
					latest = sighting,
					steers = {},
					standing = sighting.position.Y,
					flight = nil,
					punch = nil,
				}
				bodies[id] = body
			end
			body.latest = sighting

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
			if way.Magnitude > 0.1 then
				table.insert(steers, { at = now, way = way })
			end
			while #steers > 0 and steers[1].at < now - LATE_SECONDS do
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
			local mayFaceElsewhere = seen.turning > TURNING
			for _, steer in steers do
				mayFaceElsewhere = mayFaceElsewhere or angleBetween(steer.way, seen.facing) > STEERS_ELSEWHERE
			end
			-- How far a runner has come since the moment the server sees them in: they went on for as long as they steered.
			local velocity, ahead = Vector3.zero, Vector3.zero
			local running = seen.speed >= STOPPED_SPEED and #steers > 0
			if running then
				local last = steers[#steers]
				velocity = last.way.Unit * math.min(seen.speed, walkSpeed)
				ahead = velocity * math.clamp(last.at - (now - LEAST_LATE_SECONDS), 0, LEAST_LATE_SECONDS)
			end
			local punch: Punch = {
				at = now,
				from = seen.position,
				trail = { { at = now, position = seen.position } },
				waiting = mayFaceElsewhere,
				expecting = #steers > 0,
				moved = seen.speed >= STOPPED_SPEED or seen.turning >= STOPPED_TURNING,
				place = seen.position,
				direction = seen.facing,
				velocity = velocity,
				aims = 0,
				flight = body.flight,
			}
			body.punch = punch
			if punch.waiting then
				return nil
			elseif not running then
				return aimFrom(punch, seen, function(at: number): Vector3
					return placeAt(punch.trail, at)
				end)
			end
			punch.place = seen.position + ahead + slidBy(punch, math.huge)
			return aimFrom(punch, seen, function(at: number): Vector3
				return punch.from + ahead + slidBy(punch, at - punch.at)
			end)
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
			elseif not stopped or (punch.expecting and not punch.moved) then
				-- Still on the way, or not even seen setting off yet.
				return nil
			end

			local turned = angleBetween(seen.facing, punch.direction)
			if not punch.waiting then
				local moved = flat(seen.position - punch.place).Magnitude
				if (moved < PLACE_STUDS and turned < FACING) or punch.aims >= MOST_AIMS then
					return nil
				elseif hasHit and turned > MOST_TURN_AFTER_HIT then
					return nil
				end
			end
			punch.waiting = false
			punch.aims += 1
			punch.place = seen.position
			punch.direction = seen.facing
			return aimFrom(punch, seen, function(at: number): Vector3
				return seen.position - slidBy(punch, math.huge) + slidBy(punch, at - punch.at)
			end)
		end,
		forget = function(id: number)
			bodies[id] = nil
		end,
	}
end

return PunchAim
