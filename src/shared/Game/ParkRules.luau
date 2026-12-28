--!strict

-- The rules of Punch-a-Pop, the lobby mini-game: where its holes are, how far a pop is out of its hole, what a round
-- pays and how long it has left. The server decides when a pop comes up and who punched it first. It only tells the
-- screens until when each pop is up; every screen raises and sinks the pops itself, by the server's clock, so they move
-- smoothly. Plain arithmetic, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

local ParkRules = {}

-- What the screens look for in the world: every pop carries this tag, until when (server time) it is up (0: it is down),
-- and whether it is golden. A player with a round running carries the last one.
ParkRules.MODEL_NAME = "PunchPark"
ParkRules.POP_TAG = "PunchAPop"
ParkRules.UP_UNTIL_ATTRIBUTE = "UpUntil"
ParkRules.GOLDEN_ATTRIBUTE = "Golden"
ParkRules.PLAYING_ATTRIBUTE = "ParkGame"
-- The parts of a pop that turn gold with it have this name.
ParkRules.SKIN = "Skin"

-- How far a pop sinks to be out of sight, in studs, and how long coming up and going down take, in seconds.
ParkRules.DEPTH = 6
local RISE_SECONDS = 0.16
local SINK_SECONDS = 0.12

-- The middle of the field, on the lobby floor.
function ParkRules.center(lobby: Config.LobbySettings): Vector3
	return lobby.center + lobby.miniGameOffset
end

-- A place in the field (across, along), on the floor.
function ParkRules.spot(lobby: Config.LobbySettings, offset: Vector2): Vector3
	return ParkRules.center(lobby) + Vector3.new(offset.X, 0, offset.Y)
end

-- Where every hole is, from the middle of the field (across, along): column by column, evenly around the middle.
function ParkRules.holes(settings: Config.ParkSettings): { Vector2 }
	local holes: { Vector2 } = {}
	for column = 1, settings.columns do
		for row = 1, settings.rows do
			table.insert(
				holes,
				Vector2.new(
					(column - (settings.columns + 1) / 2) * settings.spacing.X,
					(row - (settings.rows + 1) / 2) * settings.spacing.Y
				)
			)
		end
	end
	return holes
end

-- Whether a pop that is up until `upUntil` (0: it is down) is up at `time` (both the server's time, in seconds).
function ParkRules.isUp(upUntil: number, time: number): boolean
	return time < upUntil
end

-- How far out of its hole a pop is on a screen (0 down, 1 up) `seconds` after it was at `from`, on its way up or down.
function ParkRules.move(from: number, isUp: boolean, seconds: number): number
	if isUp then
		return math.min(1, from + seconds / RISE_SECONDS)
	end
	return math.max(0, from - seconds / SINK_SECONDS)
end

-- How far below its place a pop is drawn when it is this far out of its hole. It shoots up fast and slows down.
function ParkRules.drop(out: number): number
	local rest = 1 - math.clamp(out, 0, 1)
	return ParkRules.DEPTH * rest * rest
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

return ParkRules
