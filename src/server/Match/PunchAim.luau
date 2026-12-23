--!strict

-- Works out how each punch goes out: from where, which way and how high, from what the server sees of its player. The
-- player's screen only says that punch was pressed.
--
-- That is harder than it sounds. A player's own computer moves their body, and the server sees that movement 0.15 to
-- 0.3 seconds late, while the press arrives almost at once (measured in Studio on 23 Dec 2026). So when a press
-- arrives, a runner is still seen about 3 studs back, and someone who just turned still faces the old way. On their own
-- screen a player stops dead when they press. So the server looks again once it has seen where they stopped, and which
-- way they face:
--
-- 1. At the press, the glove goes out at once from the body the server sees, and goes along with it. A player who may be
--    turning is the exception: their glove waits, so it never goes the wrong way.
-- 2. As soon as the body has come to a stop (or after Config.glove.settleSeconds), the glove's whole way out is
--    followed again from there (see Punches.aim). For somebody who stood still, nothing changes.
--
-- Three things do arrive almost at once: that a player jumped, that they landed, and which way they steer. A jump always
-- goes up and down the same way, so the height of the glove is worked out from the moment of the jump, instead of from
-- the late body. The glove goes up and down with the body, as every screen draws it.
--
-- Plain numbers and positions on the time it is given, so every rule can be tested. PunchService feeds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Punches = require(script.Parent.Punches)

-- Since when a body is in the air, and how fast it went up when it left the ground, in studs per second (0 when it did
-- not jump but fell).
export type Air = { since: number, speed: number }

-- What the server sees of a player at one moment.
export type Sighting = {
	-- Where the middle of their body is, the way it faces (flat), and where it holds its glove.
	position: Vector3,
	facing: Vector3,
	held: Vector3,
	-- How fast it moves along the ground (studs per second) and turns (radians per second).
	speed: number,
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
	-- What the glove is aimed by now: the place of the body and the way it faces.
	place: Vector3,
	direction: Vector3,
	-- How often it was aimed anew.
	aims: number,
	-- The jump (or fall) the player was in when they pressed, and when they landed.
	air: Air?,
	landedAt: number?,
	-- How high the middle of the body is when it stands, for a player in or just out of the air: the server still sees
	-- them somewhere on the way. Nil for anyone else: their body is as high as it is seen.
	standing: number?,
}

type Body = {
	latest: Sighting,
	-- When they last steered, and which way, over the last moment.
	steers: { { at: number, way: Vector3 } },
	-- How high the middle of the body is when it stands: as it was last seen well after any jump.
	standing: number,
	landedAt: number,
	punch: Punch?,
}

local PunchAim = {}

-- The server sees a body at most about this much late, in seconds, while a player just runs, turns and jumps.
local LATE_SECONDS = 0.25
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

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- The angle between two directions, in radians.
local function angleBetween(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))
end

-- `gravity`: how fast falling bodies speed up, in studs per second per second.
function PunchAim.new(glove: Config.GloveSettings, gravity: number): PunchAim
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

	-- How high the middle of the body is at time `at`, when it is seen at the height of `place`.
	local function heightAt(punch: Punch, at: number, place: Vector3): number
		local standing = punch.standing
		if standing == nil then
			return place.Y
		end
		local air, landedAt = punch.air, punch.landedAt
		if air == nil or at <= air.since or (landedAt ~= nil and at >= landedAt) then
			return standing
		end
		local seconds = at - air.since
		return standing + air.speed * seconds - gravity * seconds * seconds / 2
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
					landedAt = -math.huge,
					punch = nil,
				}
				bodies[id] = body
			end
			if sighting.air == nil and body.latest.air ~= nil then
				body.landedAt = now
			end
			body.latest = sighting
			-- Right after a jump, the server still sees the body in the air.
			if sighting.air == nil and now - body.landedAt >= LATE_SECONDS then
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

			local punch = body.punch
			if punch ~= nil then
				table.insert(punch.trail, { at = now, position = sighting.position })
				if punch.air == nil and sighting.air ~= nil then
					-- They jumped just before they pressed: word of it came in a moment after the press.
					punch.air = sighting.air
					punch.standing = body.standing
				elseif punch.air ~= nil and punch.landedAt == nil and sighting.air == nil then
					punch.landedAt = now
				end
			end
		end,
		pressed = function(id: number, now: number): Punches.Aim?
			local body = bodies[id]
			if body == nil then
				return nil
			end
			local seen = body.latest
			local mayFaceElsewhere = seen.turning > TURNING
			for _, steer in body.steers do
				mayFaceElsewhere = mayFaceElsewhere or angleBetween(steer.way, seen.facing) > STEERS_ELSEWHERE
			end
			local punch: Punch = {
				at = now,
				from = seen.position,
				trail = { { at = now, position = seen.position } },
				waiting = mayFaceElsewhere,
				expecting = #body.steers > 0,
				moved = seen.speed >= STOPPED_SPEED or seen.turning >= STOPPED_TURNING,
				place = seen.position,
				direction = seen.facing,
				aims = 0,
				air = seen.air,
				landedAt = nil,
				standing = if seen.air ~= nil or now - body.landedAt < LATE_SECONDS then body.standing else nil,
			}
			body.punch = punch
			if punch.waiting then
				return nil
			end
			return aimFrom(punch, seen, function(at: number): Vector3
				return placeAt(punch.trail, at)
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
			return aimFrom(punch, seen, function(_at: number): Vector3
				return seen.position
			end)
		end,
		forget = function(id: number)
			bodies[id] = nil
		end,
	}
end

return PunchAim
