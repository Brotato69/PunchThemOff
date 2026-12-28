--!strict

-- Where things are in the lobby, worked out from Config.lobby: the floor, and where players appear. Plain arithmetic, so
-- every rule can be tested.
local Config = require(script.Parent.Parent.Config)

local LobbyLayout = {}

-- Artwork with this tag turns see-through on a player's screen while it is between their camera and their character.
LobbyLayout.SEE_THROUGH_TAG = "SeeThrough"

-- Feet this far above the lobby floor (or lower) count as standing on it, in studs. A fighter thrown onto the lobby is
-- out; one flying high over it is not yet (they may still come down in the water beyond).
local STANDING_REACH = 3
-- The middle of a body this far below the floor or this far above it still counts as in the lobby, in studs.
local BODY_BELOW = 1
local BODY_ABOVE = 20

-- The point on the floor where players appear.
function LobbyLayout.spawnPoint(settings: Config.LobbySettings): Vector3
	return settings.center + settings.spawnOffset
end

-- On the floor at the spawn point, facing the arena.
function LobbyLayout.spawnFrame(settings: Config.LobbySettings): CFrame
	local from = LobbyLayout.spawnPoint(settings)
	return CFrame.lookAt(from, from - Vector3.zAxis)
end

-- Whether a point is above (or below) the lobby floor, looking straight down.
function LobbyLayout.isOverFloor(settings: Config.LobbySettings, position: Vector3): boolean
	local offset = position - settings.center
	return math.abs(offset.X) <= settings.size.X / 2 and math.abs(offset.Z) <= settings.size.Y / 2
end

-- Whether feet at this point stand on the lobby floor (or are about to land on it).
function LobbyLayout.isStandingOn(settings: Config.LobbySettings, feet: Vector3): boolean
	return LobbyLayout.isOverFloor(settings, feet) and feet.Y <= settings.center.Y + STANDING_REACH
end

-- Whether a body with its middle here is in the lobby: on the island or jumping on it, not in the water around it.
function LobbyLayout.holds(settings: Config.LobbySettings, middle: Vector3): boolean
	local height = middle.Y - settings.center.Y
	return LobbyLayout.isOverFloor(settings, middle) and height >= -BODY_BELOW and height <= BODY_ABOVE
end

-- Whether the straight line from one point to another goes through a box (`frame` is its middle, `half` half its size).
function LobbyLayout.crosses(frame: CFrame, half: Vector3, from: Vector3, to: Vector3): boolean
	local start = frame:PointToObjectSpace(from)
	local along = frame:PointToObjectSpace(to) - start
	-- The part of the line (0 to 1) that is between each pair of opposite sides: the line goes through the box when some
	-- of it is between all three.
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local at, step, reach =
			(start :: any)[axis] :: number, (along :: any)[axis] :: number, (half :: any)[axis] :: number
		if math.abs(step) < 1e-6 then
			if math.abs(at) > reach then
				return false
			end
			continue
		end
		local first, second = (-reach - at) / step, (reach - at) / step
		enter = math.max(enter, math.min(first, second))
		leave = math.min(leave, math.max(first, second))
	end
	return enter <= leave
end

return LobbyLayout
