--!strict

-- What a punch does to the body it hits, and when a knocked-down body gets back up. Plain arithmetic, so every rule can
-- be tested without a running game. The throw grows with damage like Bombastic's (BombRules), but much more steeply, so
-- that three punches are enough to throw a player off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local KnockRules = {}

-- Set on a body (by the server) while it is down: thrown, lying, or getting up. It cannot punch or move then.
KnockRules.DOWN_ATTRIBUTE = "KnockedDown"
-- Set on a body (by the server) for the short while after it stood up in which it cannot be hit.
KnockRules.PROTECTED_ATTRIBUTE = "HitProtected"

-- How fast a hit throws a body sideways, by the damage it has after the hit: from `side` at 0% to `sideAt100` at 100%,
-- slowly at first and steeply near 100% (see Config.knockback.growth), and further still past 100%.
function KnockRules.sideSpeed(damage: number, settings: Config.KnockbackSettings): number
	local share = math.max(damage, 0) / 100
	return settings.side + (settings.sideAt100 - settings.side) * share ^ settings.growth
end

-- The throw a punch going in `direction` (flat along the ground) gives a body that has `damageAfter` percent damage
-- with this punch counted: sideways along the punch, stronger the more damage, and always equally high.
function KnockRules.impulse(direction: Vector3, damageAfter: number, settings: Config.KnockbackSettings): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local along = if flat.Magnitude > 1e-4 then flat.Unit else Vector3.zero
	return along * KnockRules.sideSpeed(damageAfter, settings) + Vector3.yAxis * settings.up
end

-- Whether a body that is down can still be hit, `downSince` being its first hit: only in the first moments of a
-- knockdown, so a quick follow-up makes a combo. After that it cannot be hit until it has stood up (and its protection
-- is over), so nobody is kept on the floor for good.
function KnockRules.inCombo(now: number, downSince: number, settings: Config.KnockdownSettings): boolean
	return now - downSince < settings.comboSeconds
end

-- Since when a knocked-down body has been lying still on the floor, or nil if it is not (still flying, sliding, or
-- over the water). `previous` is what this said last time.
function KnockRules.stillSince(
	previous: number?,
	now: number,
	speed: number,
	overFloor: boolean,
	settings: Config.KnockdownSettings
): number?
	if overFloor and speed < settings.stillSpeed then
		return previous or now
	end
	return nil
end

-- Whether a knocked-down body may start to get up: long enough after the last hit, and lying still for a moment (or,
-- for a body that never quite lies still, after the longest wait, as long as it is over the floor).
function KnockRules.readyToStand(
	now: number,
	lastHitAt: number,
	stillSince: number?,
	overFloor: boolean,
	settings: Config.KnockdownSettings
): boolean
	local down = now - lastHitAt
	if down < settings.minDownSeconds then
		return false
	end
	if stillSince ~= nil and now - stillSince >= settings.lieSeconds then
		return true
	end
	return overFloor and down >= settings.maxDownSeconds
end

return KnockRules
