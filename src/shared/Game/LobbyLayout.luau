--!strict

-- Where things are in the lobby, worked out from Config.lobby: the floor, where players appear, where the training
-- dummy stands and the spot kept free for the mini-game. Plain arithmetic, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

local LobbyLayout = {}

-- Feet this far above the lobby floor (or lower) count as standing on it, in studs. A fighter thrown onto the lobby is
-- out; one flying high over it is not yet (they may still come down in the water beyond).
local STANDING_REACH = 3

-- The point on the floor where players appear.
function LobbyLayout.spawnPoint(settings: Config.LobbySettings): Vector3
	return settings.center + settings.spawnOffset
end

-- The point on the floor where the training dummy stands.
function LobbyLayout.dummyPoint(settings: Config.LobbySettings): Vector3
	return settings.center + settings.dummyOffset
end

-- On the floor at the spawn point, facing the training dummy.
function LobbyLayout.spawnFrame(settings: Config.LobbySettings): CFrame
	local from = LobbyLayout.spawnPoint(settings)
	local to = LobbyLayout.dummyPoint(settings)
	return CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
end

-- On the floor at the dummy's spot, facing the players who appear.
function LobbyLayout.dummyFrame(settings: Config.LobbySettings): CFrame
	local from = LobbyLayout.dummyPoint(settings)
	local to = LobbyLayout.spawnPoint(settings)
	return CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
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

return LobbyLayout
