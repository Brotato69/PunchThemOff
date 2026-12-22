--!strict

-- How a punch moves and what it hits, as plain numbers, so the server (which decides hits) and every screen (which draws
-- the glove) agree, and the rules can be tested.
--
-- A punch: the glove shoots straight ahead from where it is held, out to `reach` studs in `extendTime`, then springs back
-- in `retractTime`. It only hits on the way out, and each body at most once per punch. When two gloves on their way out
-- touch, both punches end in a clash: nobody is hit, and both gloves spring straight back from where they met.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local PunchRules = {}

-- How long a whole punch takes, out and back, in seconds. The player cannot move or punch again during it.
function PunchRules.duration(glove: Config.GloveSettings): number
	return glove.extendTime + glove.retractTime
end

-- How far out the glove is (0 to `reach` studs, beyond where it is held) this long after the punch started.
-- It shoots out fast and slows at the end, then springs back slowly at first and fast at the end.
function PunchRules.extension(elapsed: number, glove: Config.GloveSettings): number
	if elapsed <= 0 then
		return 0
	elseif elapsed < glove.extendTime then
		local progress = elapsed / glove.extendTime
		return glove.reach * (1 - (1 - progress) ^ 2)
	elseif elapsed < PunchRules.duration(glove) then
		local progress = (elapsed - glove.extendTime) / glove.retractTime
		return glove.reach * (1 - progress ^ 2)
	end
	return 0
end

-- Whether the glove is still on its way out (the only time it can hit).
function PunchRules.isExtending(elapsed: number, glove: Config.GloveSettings): boolean
	return elapsed >= 0 and elapsed < glove.extendTime
end

-- How far out the glove has got on its way out, `elapsed` seconds after the punch started: as `extension`, but it stays
-- fully out once the extend time is over (the server only follows a glove on its way out).
function PunchRules.outward(elapsed: number, glove: Config.GloveSettings): number
	if elapsed >= glove.extendTime then
		return glove.reach
	end
	return PunchRules.extension(elapsed, glove)
end

-- How far out a glove that clashed `fromExtension` studs out is, `sinceClash` seconds later: it springs straight back,
-- slowly at first and fast at the end, in the glove's retract time.
function PunchRules.springBack(fromExtension: number, sinceClash: number, glove: Config.GloveSettings): number
	if sinceClash <= 0 then
		return fromExtension
	elseif sinceClash >= glove.retractTime then
		return 0
	end
	local progress = sinceClash / glove.retractTime
	return fromExtension * (1 - progress ^ 2)
end

-- How long a punch keeps the player locked in place, in seconds: out and back, and a moment longer when it hit nobody.
function PunchRules.lockTime(missed: boolean, glove: Config.GloveSettings): number
	return PunchRules.duration(glove) + (if missed then glove.missRecovery else 0)
end

-- How long a punch that ended in a clash `elapsed` seconds after it started keeps the player locked, counted from its
-- start: until the glove has sprung back and the player has landed from the hop, whichever is later. A clash is no miss,
-- so there is no extra moment.
function PunchRules.clashLockTime(elapsed: number, glove: Config.GloveSettings): number
	return math.max(elapsed, 0) + math.max(glove.retractTime, glove.clashHopSeconds)
end

-- Whether a new punch may start, `sinceLast` seconds after the last one started (nil: no punch before), when the last
-- one keeps the player locked for `lockTime` seconds from its start. A press may come a little early, for lag.
function PunchRules.mayStartAfter(sinceLast: number?, lockTime: number, glove: Config.GloveSettings): boolean
	if sinceLast == nil then
		return true
	end
	return sinceLast >= lockTime - glove.startSlack
end

-- Whether a new punch may start, `sinceLast` seconds after the last one started (nil: no punch before). `missed`: the
-- last punch hit nobody, which keeps the player locked a moment longer.
function PunchRules.canStart(sinceLast: number?, missed: boolean, glove: Config.GloveSettings): boolean
	return PunchRules.mayStartAfter(sinceLast, PunchRules.lockTime(missed, glove), glove)
end

-- Where a body counts as being, for hits: the middle of a standard-size body standing where it stands. Every avatar,
-- small or large, is hit (and punches) as this same size, so none has an advantage. `legHeight` is how far the body's
-- feet are below the middle of its HumanoidRootPart.
function PunchRules.standardMiddle(rootPosition: Vector3, legHeight: number, glove: Config.GloveSettings): Vector3
	return rootPosition + Vector3.yAxis * (glove.standardMiddle - legHeight)
end

-- The direction a character faces, flat along the ground. Straight down or up counts as facing -Z.
function PunchRules.flatDirection(look: Vector3): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-4 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

-- Where the glove is held (its middle) when not punching, for a body at `rootPosition` facing `direction`.
function PunchRules.heldPosition(rootPosition: Vector3, direction: Vector3, glove: Config.GloveSettings): Vector3
	return rootPosition + direction * glove.heldDistance + Vector3.new(0, glove.heldHeight, 0)
end

-- Where the middle of a glove held at `held` is when it is `extension` studs out along `direction`.
function PunchRules.glovePosition(held: Vector3, direction: Vector3, extension: number): Vector3
	return held + direction * extension
end

-- How far `point` is from the straight stretch between `from` and `to`.
function PunchRules.distanceToStretch(point: Vector3, from: Vector3, to: Vector3): number
	local stretch = to - from
	local lengthSquared = stretch:Dot(stretch)
	if lengthSquared < 1e-9 then
		return (point - from).Magnitude
	end
	local along = math.clamp((point - from):Dot(stretch) / lengthSquared, 0, 1)
	return (point - (from + stretch * along)).Magnitude
end

-- Whether two gloves on their way out touch. Each glove where it is now (`a`, `b`) is checked against the stretch the
-- other one covered on its way out over the last `lagForgiveness` seconds (from `aFrom` to `a`, from `bFrom` to `b`),
-- as a glove hits a body where that body was a moment ago, to make up for lag. They touch when their middles come no
-- further apart than two glove radii. Also returns how close they came.
function PunchRules.glovesTouch(
	a: Vector3,
	aFrom: Vector3,
	b: Vector3,
	bFrom: Vector3,
	glove: Config.GloveSettings
): (boolean, number)
	local closest = math.min(PunchRules.distanceToStretch(a, bFrom, b), PunchRules.distanceToStretch(b, aFrom, a))
	return closest <= 2 * glove.hitRadius, closest
end

-- Whether the glove, moving from `fromExtension` to `toExtension` studs out from `held` along `direction`, touches a
-- body whose middle is at `body`.
function PunchRules.hits(
	held: Vector3,
	direction: Vector3,
	fromExtension: number,
	toExtension: number,
	body: Vector3,
	glove: Config.GloveSettings
): boolean
	-- Height: the glove must be between the body's feet and the top of its head.
	local height = held.Y - body.Y
	if height < -glove.bodyBelow or height > glove.bodyAbove then
		return false
	end
	-- Seen from above: how close the body comes to the stretch the glove swept.
	local flatHeld = Vector3.new(held.X, 0, held.Z)
	local flatBody = Vector3.new(body.X, 0, body.Z)
	local along = math.clamp((flatBody - flatHeld):Dot(direction), fromExtension, toExtension)
	local closest = flatHeld + direction * along
	return (flatBody - closest).Magnitude <= glove.hitRadius + glove.bodyRadius
end

return PunchRules
