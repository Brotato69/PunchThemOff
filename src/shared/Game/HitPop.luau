--!strict

-- How a screen lets a body fly off the moment it knows about a hit. Roblox draws a body that somebody else moves 0.2
-- seconds late (to draw it smoothly), so without this a hit body stood still for that long after the bang (measured in
-- Studio on 30 Dec 2026). The server says with every hit which way the glove went and where the body stood, so every
-- screen can work out how it is thrown: it moves the body it draws straight to where it flies a moment after the hit, and
-- Roblox carries on from there. Only the picture moves: where the body really is, is the server's.
--
-- Plain arithmetic, so every rule can be tested. HitPops moves the bodies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local HitPop = {}

-- How far to move a body that is drawn at `from`, that stood at `place` when it was hit and was thrown with `impulse`.
-- Nil: not at all, because it is drawn too far from where it was hit (it would jump).
function HitPop.move(
	from: Vector3,
	place: Vector3,
	impulse: Vector3,
	gravity: number,
	settings: Config.EffectSettings
): Vector3?
	if (place - from).Magnitude > settings.popMostGap then
		return nil
	end
	-- A hard punch throws so far in this time that the body would seem to skip a part of its flight.
	local side = Vector3.new(impulse.X, 0, impulse.Z).Magnitude
	local seconds = settings.popFlightSeconds
	if side * seconds > settings.popMostStuds then
		seconds = settings.popMostStuds / side
	end
	return place + impulse * seconds - Vector3.yAxis * gravity / 2 * seconds * seconds - from
end

-- Which share of that move the body has made this long after the hit: fast at first, then slower.
function HitPop.share(elapsed: number, settings: Config.EffectSettings): number
	if elapsed <= 0 then
		return 0
	elseif elapsed >= settings.popSeconds then
		return 1
	end
	return 1 - (1 - elapsed / settings.popSeconds) ^ 2
end

return HitPop
