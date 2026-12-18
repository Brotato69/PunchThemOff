--!strict

-- How big a hit is, and what that means on the screen (adapted from Bombastic's ImpactRules): how hard the camera of the
-- player who was hit shakes, how far the picture zooms in, how big the comic burst is drawn and how loud the thud is.
-- A hit is bigger the more damage the victim has after it, because that is also how far it throws them. Only numbers
-- in and numbers out, so every rule can be tested without a camera.
local Config = require(script.Parent.Parent.Config)

export type Shake = {
	-- How far the camera moves at the start, in studs, and how long the shaking lasts.
	studs: number,
	seconds: number,
}

export type Zoom = {
	-- How many degrees of view the picture zooms in at the strongest moment, how fast it gets there and how long it
	-- takes to ease back.
	degrees: number,
	inSeconds: number,
	outSeconds: number,
}

local ImpactRules = {}

-- How big a hit is: the victim's damage after it compared with `fullHitDamage`, kept between the smallest and the
-- biggest size. Anything that is not a real number counts as the smallest hit.
function ImpactRules.size(damageAfter: number, settings: Config.ImpactSettings): number
	if damageAfter ~= damageAfter or damageAfter <= 0 or settings.fullHitDamage <= 0 then
		return settings.smallestHit
	end
	return math.clamp(damageAfter / settings.fullHitDamage, settings.smallestHit, settings.biggestHit)
end

-- How much bigger than normal the burst and the ring are drawn for a hit of this size. It grows with the hit, but
-- more slowly, so a small hit is still easy to see and a big one does not fill the screen.
function ImpactRules.drawScale(size: number): number
	return math.sqrt(math.max(size, 0))
end

-- How loud the hit sounds, as a share of its listed volume: it grows with the drawn size, between the quietest and the
-- loudest share.
function ImpactRules.loudness(size: number, settings: Config.ImpactSettings): number
	return math.clamp(ImpactRules.drawScale(size), settings.quietestHit, settings.loudestHit)
end

-- The camera shake for a hit of this size. `share` is how much of it this player feels: 1 for the player who was hit,
-- `attackerShare` for the one who punched.
function ImpactRules.shake(size: number, share: number, settings: Config.ImpactSettings): Shake
	return {
		studs = settings.shakeStuds * size * math.max(share, 0),
		seconds = settings.shakeSeconds + settings.shakeExtraSeconds * size,
	}
end

-- How far the camera is moved this long after the hit: the full shake at first, fading out evenly to nothing.
function ImpactRules.shakeStrength(shake: Shake, elapsed: number): number
	if elapsed < 0 or elapsed >= shake.seconds then
		return 0
	end
	return shake.studs * (1 - elapsed / shake.seconds)
end

-- The zoom for a hit of this size, for a player who feels `share` of it.
function ImpactRules.zoom(size: number, share: number, settings: Config.ImpactSettings): Zoom
	return {
		degrees = settings.zoomDegrees * size * math.max(share, 0),
		inSeconds = settings.zoomInSeconds,
		outSeconds = settings.zoomOutSeconds,
	}
end

-- How many degrees of view are taken off this long after the hit (the picture zooms in): up to the full amount
-- quickly, then back to nothing, slowing down as it settles.
function ImpactRules.zoomOffset(zoom: Zoom, elapsed: number): number
	if elapsed < 0 or elapsed >= zoom.inSeconds + zoom.outSeconds then
		return 0
	end
	if elapsed < zoom.inSeconds then
		return zoom.degrees * (elapsed / zoom.inSeconds)
	end
	local settled = (elapsed - zoom.inSeconds) / zoom.outSeconds
	return zoom.degrees * (1 - settled) ^ 2
end

-- How long the whole feeling lasts: the longer of the shake and the zoom.
function ImpactRules.totalSeconds(shake: Shake, zoom: Zoom): number
	return math.max(shake.seconds, zoom.inSeconds + zoom.outSeconds)
end

return ImpactRules
