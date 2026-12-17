--!strict

-- How a punch moves and what it hits, as plain numbers, so the server (which decides hits) and every screen (which draws
-- the glove) agree, and the rules can be tested.
--
-- A punch: the glove shoots straight ahead from where it is held, out to `reach` studs in `extendTime`, then springs back
-- in `retractTime`. It only hits on the way out, and each body at most once per punch.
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

-- How long a punch keeps the player locked in place, in seconds: out and back, and a moment longer when it hit nobody.
function PunchRules.lockTime(missed: boolean, glove: Config.GloveSettings): number
	return PunchRules.duration(glove) + (if missed then glove.missRecovery else 0)
end

-- Whether a new punch may start, `sinceLast` seconds after the last one started (nil: no punch before). `missed`: the
-- last punch hit nobody, which keeps the player locked a moment longer.
function PunchRules.canStart(sinceLast: number?, missed: boolean, glove: Config.GloveSettings): boolean
	if sinceLast == nil then
		return true
	end
	return sinceLast >= PunchRules.lockTime(missed, glove) - glove.startSlack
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
