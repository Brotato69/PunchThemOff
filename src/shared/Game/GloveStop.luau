--!strict

-- How far out a screen draws a glove that has hit somebody. The body it hit stands still until the server has said that
-- it was a hit (0.1 to 0.2 seconds), so a glove that simply went on shot right through it (seen in Studio on 31 Dec
-- 2026). So the glove presses into the body a little and stops there, pushes it along when it flies off, and never passes
-- it. When it hits somebody else further on as well, it goes on to the furthest of them.
--
-- That is only its picture: the server decides whom it hits, and there it always goes all the way out. Plain arithmetic,
-- so every rule can be tested. GloveView draws the gloves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

-- One body a glove hit: how far out the glove may go while that body stays where it was, and where that was.
export type Stop = { extension: number, place: Vector3 }

local GloveStop = {}

-- The stop of a glove that is held at `held`, punches this way and touched a body at `point`, when the middle of that
-- body was at `place`.
function GloveStop.new(
	held: Vector3,
	direction: Vector3,
	point: Vector3,
	place: Vector3,
	glove: Config.GloveSettings,
	settings: Config.EffectSettings
): Stop
	-- The glove touches with the outside of a ball, so its middle was not there yet.
	local radius = glove.hitRadius + glove.bodyContactTolerance
	local along = (point - held):Dot(direction)
	local aside = (point - held - direction * along).Magnitude
	local touched = along - math.sqrt(math.max(radius * radius - aside * aside, 0))
	return { extension = math.max(touched, 0) + settings.pressStuds, place = place }
end

-- How far out the glove may go now that the middle of that body is at `place`: further only as the body goes along with
-- the punch.
function GloveStop.limit(stop: Stop, direction: Vector3, place: Vector3): number
	return stop.extension + math.max((place - stop.place):Dot(direction), 0)
end

return GloveStop
