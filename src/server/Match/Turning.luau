--!strict

-- Works out which way a player faces right now, from which way they steer.
--
-- A player's own computer turns their body towards the way they steer, and the server sees that 0.15 to 0.3 seconds late
-- (see PunchAim), or up to half a second when they had stood still for long. But which way they steer is not late, and a
-- body always turns in the same way: every moment it covers the same share of the angle that is left, from any angle,
-- standing, running or in the air, and not at all while a punch keeps it in place (measured in Studio on 29 and 30 Dec
-- 2026). So the server turns a facing of its own along with the steering, and knows which way a player faces before it
-- sees it.
--
-- Not every body turns as its player steers: in first person, or with the mouse locked, it faces where the camera looks.
-- Everybody is taken to turn along, until what the server sees of them while they steer cannot be what it worked out.
-- From then on it goes by the camera instead: the way a player with keys steers turns along with their camera (and jumps
-- by an eighth of a turn or more when they press other keys), so the body faces the way it is seen, and on by what the
-- camera turned since then. When a body turns as its player steers for a while, it is taken to turn along again.
--
-- Plain angles on the time it is given, so every rule can be tested. One of these belongs to one body.
local Turning = {}

-- What keeps a body from turning as its player steers: nothing ("Free"), their own punch ("Locked": it stays as it is),
-- or the server, which moves the body itself ("Held": knocked down, or the 3-2-1 before a fight).
export type Hold = "Free" | "Locked" | "Held"

export type Turning = {
	-- What the server sees of the body at this moment: the way it faces, and the way its player steers (both flat; zero for
	-- a player who does not steer).
	see: (now: number, facing: Vector3, steering: Vector3, hold: Hold) -> (),
	-- The way the body faces by now, and how far off that may be either way, in radians. Nil when nobody can say.
	facing: () -> (Vector3?, number),
	-- Whether the body turns as its player steers.
	follows: () -> boolean,
}

-- One moment. `angle`: the facing that was worked out for it; it may just as well have been `other` (see ABOUT_FACE).
-- `seen`: the facing the server saw then. `swung`: how far the camera had turned by then, as far as the steering tells.
-- `silent`: for how many seconds the player had not steered by then.
type Mark = { at: number, angle: number, other: number?, seen: number, swung: number, silent: number }

-- How fast a body turns: after a moment of `seconds`, exp(-TURN_RATE * seconds) of the angle is left. (8.4 to 8.9 at 60
-- frames a second, and 10.8 at 20.)
local TURN_RATE = 8.6
-- What is seen of a body belongs to a moment this long ago, in seconds: at least, mostly, and at most (after they stood
-- still for long; it is 0.3 for anybody who moves).
local LEAST_LATE_SECONDS = 0.1
local LATE_SECONDS = 0.2
local MOST_LATE_MOVING_SECONDS = 0.3
local MOST_LATE_SECONDS = 0.5
-- What is seen may be this far off what was worked out for that moment, in radians.
local AGREES = math.rad(15)
-- What was worked out counts once it has agreed with what is seen for this long.
local TRUSTED_SECONDS = 0.35
-- How far off the worked-out facing may be, as a share of the angle that is left to turn: word of the steering comes up
-- to 0.05 seconds early or late, and a slow screen turns its player's body a little faster.
local DOUBT_SHARE = 0.5
-- Once it may be further off than this, in radians, nobody can say which way the body faces.
local MOST_DOUBT = math.rad(60)
-- A body that turns further than this may turn round either way: nobody can say which.
local ABOUT_FACE = math.rad(170)
-- A body that was seen facing one way (this close, in radians) for this long is not turning.
local STEADY = math.rad(2)
local STEADY_SECONDS = 0.1
-- A body that is seen facing otherwise than was worked out, for this long while its player steers, does not turn along.
-- That time does not start anew once the two agree, but runs back at this share of its speed: when somebody with their
-- mouse locked steps left and right quickly, the worked-out facing sweeps past the real one at every step.
local AGAINST_SECONDS = 0.25
local AGAINST_BACK_SHARE = 0.5
-- And one that is seen facing as was worked out for this long, while it turned this far in all, in radians, does.
local AGAIN_SECONDS = 2
local AGAIN_TURN = math.rad(180)
-- Keys steer in steps of this much, in radians, seen from the camera.
local KEY_STEP = math.rad(45)
-- Steering weaker than this does not count (a thumbstick at rest).
local LEAST_STEERING = 0.1

-- An angle brought back to between half a turn left and half a turn right.
local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function angleOf(way: Vector3): number
	return math.atan2(way.X, way.Z)
end

local function wayOf(angle: number): Vector3
	return Vector3.new(math.sin(angle), 0, math.cos(angle))
end

-- How far `angle` is from the shortest turn between two angles (0: it is passed on the way).
local function awayFromTurn(angle: number, from: number, to: number): number
	local turn, along = wrap(to - from), wrap(angle - from)
	if turn < 0 then
		turn, along = -turn, -along
	end
	if along >= 0 and along <= turn then
		return 0
	end
	return math.min(math.abs(along), math.abs(wrap(along - turn)))
end

-- `known`: whether this player's body turned as they steered before they got this one (see `follows`).
function Turning.new(known: boolean?): Turning
	local follows = known ~= false
	-- The worked-out facing now, the other one it may be just as well, and how far off each may be.
	local angle = 0
	local other: number? = nil
	local doubt = 0
	-- What the server sees now, and the totals of the marks.
	local seen, swung, silent = 0, 0, 0
	-- The last moments, oldest first. The first is from before the span that is looked at.
	local marks: { Mark } = {}
	local lastAt: number? = nil
	-- The way the player steers (nil: not at all).
	local goal: number? = nil
	-- Since when the worked-out facing has not turned, and since when the body was seen facing one way, and which.
	local restingSince = 0
	local steadySince = 0
	local steadyAngle = 0
	-- Since when what is seen agrees with what was worked out (nil while it does not), and how far the body turned in that
	-- time. And for how long it has not agreed while the player steered (see AGAINST_SECONDS).
	local agreesSince: number? = nil
	local turned = 0
	local against = 0

	local function mark(now: number)
		table.insert(marks, { at = now, angle = angle, other = other, seen = seen, swung = swung, silent = silent })
		while #marks > 2 and marks[2].at <= now - MOST_LATE_SECONDS do
			table.remove(marks, 1)
		end
	end

	-- The last mark from at least so many seconds ago.
	local function ago(now: number, seconds: number): Mark
		for index = #marks, 2, -1 do
			if marks[index].at <= now - seconds then
				return marks[index]
			end
		end
		return marks[1]
	end

	-- Turns the worked-out facing on towards the way the player steers, for so many seconds.
	local function turn(now: number, towards: number, seconds: number)
		local share = math.exp(-TURN_RATE * seconds)
		local left = wrap(towards - angle)
		if math.abs(left) > STEADY then
			restingSince = now
		end
		if other == nil and math.abs(left) > ABOUT_FACE then
			other = towards + left
		end
		angle = wrap(towards - left * share)
		doubt = math.max(doubt, math.abs(left) * DOUBT_SHARE) * share
		turned += math.abs(left) * (1 - share)
		if other ~= nil then
			local otherLeft = wrap(towards - other) * share
			-- Both have come round: they are the same again.
			other = if math.max(math.abs(otherLeft), math.abs(left)) < STEADY then nil else wrap(towards - otherLeft)
		end
	end

	-- Whether what is seen now can be a body that turned as it was worked out.
	local function agrees(now: number): boolean
		local nearest = math.huge
		for index, current in marks do
			if index > 1 and current.at > now - LEAST_LATE_SECONDS then
				break
			end
			local after = marks[index + 1] or current
			nearest = math.min(nearest, awayFromTurn(seen, current.angle, after.angle))
			if current.other ~= nil then
				nearest = math.min(nearest, awayFromTurn(seen, current.other, after.other or after.angle))
			end
		end
		if nearest > AGREES then
			return false
		elseif now - steadySince < MOST_LATE_SECONDS - LEAST_LATE_SECONDS then
			return true
		end
		-- It was seen facing this way for so long that it faced this way at the start of the span too, however late the
		-- server sees it.
		local first = marks[1]
		local away = math.abs(wrap(seen - first.angle))
		if first.other ~= nil then
			away = math.min(away, math.abs(wrap(seen - first.other)))
		end
		return away <= AGREES
	end

	-- Finds out whether the body turns as its player steers, after a step of so many seconds.
	local function judge(now: number, seconds: number)
		if agrees(now) then
			local since = agreesSince or now
			agreesSince = since
			against = math.max(0, against - seconds * AGAINST_BACK_SHARE)
			if not follows and now - since >= AGAIN_SECONDS and turned >= AGAIN_TURN then
				follows, against = true, 0
			end
		else
			agreesSince = nil
			turned = 0
			against += if goal ~= nil then seconds else 0
			follows = follows and against < AGAINST_SECONDS
		end
	end

	-- The way a body faces that turns with the camera, and how far off that may be.
	local function byCamera(now: number): (number, number)
		local since = swung - ago(now, LATE_SECONDS).swung
		local least = swung - ago(now, LEAST_LATE_SECONDS).swung
		local most = swung - ago(now, MOST_LATE_MOVING_SECONDS).swung
		-- While the player does not steer, nothing tells how their camera turns. But it is seen turning.
		local before = ago(now, LEAST_LATE_SECONDS)
		local seconds = now - before.at
		local speed = if seconds > 0 then math.abs(wrap(seen - before.seen)) / seconds else 0
		local untold = speed * (silent - ago(now, LATE_SECONDS).silent)
		return seen + since, math.max(math.abs(least - since), math.abs(most - since)) + untold
	end

	return {
		see = function(now: number, facing: Vector3, steering: Vector3, hold: Hold)
			local before = lastAt
			lastAt = now
			seen = angleOf(facing)
			if before == nil or math.abs(wrap(seen - steadyAngle)) > STEADY then
				steadySince, steadyAngle = now, seen
			end
			if before == nil or hold == "Held" then
				-- The body faces as it is seen, and what was seen before says nothing about it.
				angle, other, doubt = seen, nil, 0
				goal = nil
				restingSince, agreesSince, turned, against = now, now, 0, 0
				table.clear(marks)
				mark(now)
				return
			end

			local seconds = now - before
			local way = Vector3.new(steering.X, 0, steering.Z)
			local towards = if hold == "Free" and way.Magnitude > LEAST_STEERING then angleOf(way) else nil
			if towards == nil then
				silent += seconds
			else
				if goal ~= nil then
					-- Whatever is not a step from one key to another, the camera turned.
					local change = wrap(towards - goal)
					swung += change - math.round(change / KEY_STEP) * KEY_STEP
				end
				turn(now, towards, seconds)
			end
			goal = towards
			mark(now)
			judge(now, seconds)
			if now - steadySince >= STEADY_SECONDS and now - restingSince >= MOST_LATE_SECONDS then
				-- It has not turned for so long that what is seen of it is how it is, and how it was.
				angle, other, doubt = seen, nil, 0
				for _, current in marks do
					current.angle, current.other = seen, nil
				end
			end
		end,
		facing = function(): (Vector3?, number)
			local now, since = lastAt, agreesSince
			if now == nil then
				return nil, 0
			end
			local way, off = angle, doubt
			if not follows then
				way, off = byCamera(now)
			elseif since == nil or now - since < TRUSTED_SECONDS then
				return nil, 0
			elseif other ~= nil then
				-- Somewhere between the two.
				local apart = wrap(other - angle)
				way, off = angle + apart / 2, off + math.abs(apart) / 2
			end
			if off > MOST_DOUBT then
				return nil, 0
			end
			return wayOf(way), off
		end,
		follows = function(): boolean
			return follows
		end,
	}
end

return Turning
