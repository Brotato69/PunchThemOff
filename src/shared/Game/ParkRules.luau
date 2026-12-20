--!strict

-- The rules of Punch Park, the lobby mini-game: where each target is at any moment, whether it is up, and how long a
-- round has left. Every target moves by the same clock (the server's time, which every screen knows), so the server
-- and all screens agree where it is without sending its position. Plain arithmetic, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

local ParkRules = {}

-- What the screens look for in the world: the park's model, the number each target carries (its place in
-- Config.park.targets), and until when (server time) a punched target is down.
ParkRules.MODEL_NAME = "PunchPark"
ParkRules.TARGET_ATTRIBUTE = "ParkTarget"
ParkRules.DOWN_ATTRIBUTE = "DownUntil"

-- How far a punched target tips over, and how long falling and popping back up take, in seconds.
local DOWN_ANGLE = math.rad(80)
local FALL_SECONDS = 0.12
local RISE_SECONDS = 0.15

-- Where a target is at `time` (the server's time, in seconds), from the middle of the park, on the floor.
function ParkRules.targetOffset(target: Config.ParkTarget, time: number): Vector3
	local turn = (time / target.swingSeconds + target.start) * 2 * math.pi
	return Vector3.new(target.lane.X, 0, target.lane.Y + math.sin(turn) * target.swing)
end

-- Whether a target that was knocked down until `downUntil` (nil: never) is up again at `time`.
function ParkRules.isUp(downUntil: number?, time: number): boolean
	return downUntil == nil or time >= downUntil
end

-- How far a target is tipped over at `time` (0 standing, up to about 80 degrees lying down), when it was knocked down
-- until `downUntil` (nil: never). It falls fast, lies down, and pops back up.
function ParkRules.tilt(downUntil: number?, time: number, settings: Config.ParkSettings): number
	if downUntil == nil then
		return 0
	end
	local downAt = downUntil - settings.targetDownSeconds
	if time < downAt then
		return 0
	elseif time < downAt + FALL_SECONDS then
		return DOWN_ANGLE * (time - downAt) / FALL_SECONDS
	elseif time < downUntil then
		return DOWN_ANGLE
	elseif time < downUntil + RISE_SECONDS then
		return DOWN_ANGLE * (1 - (time - downUntil) / RISE_SECONDS)
	end
	return 0
end

-- The coins a round with this score earns: one for every `pointsPerCoin` points, at most `coinsPerRound`. (The daily
-- limit is kept with the player's data, see PlayerProfile.payPark.)
function ParkRules.coinsFor(score: number, settings: Config.ParkSettings): number
	if score ~= score then
		return 0
	end
	return math.clamp(math.floor(score / settings.pointsPerCoin), 0, settings.coinsPerRound)
end

-- Whole seconds left in a round that ends at `endsAt`, rounded up, never below 0.
function ParkRules.secondsLeft(endsAt: number, time: number): number
	return math.max(0, math.ceil(endsAt - time))
end

-- The middle of the park on the lobby floor.
function ParkRules.center(lobby: Config.LobbySettings): Vector3
	return lobby.center + lobby.miniGameOffset
end

-- A place in the park (across, along), on the floor.
function ParkRules.spot(lobby: Config.LobbySettings, offset: Vector2): Vector3
	return ParkRules.center(lobby) + Vector3.new(offset.X, 0, offset.Y)
end

return ParkRules
