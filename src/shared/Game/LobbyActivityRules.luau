--!strict

-- The rules of what players do in the lobby: who stands in the field of Punch-a-Pop and how many pops that brings up,
-- where the places for the tutorial are, and who is paid for knocking off a hopping dummy. The server owns the rounds,
-- the hits and the rewards. Plain arithmetic, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)
local ParkRules = require(script.Parent.ParkRules)

local LobbyActivityRules = {}

-- A player who has a training dummy of their own carries this: how many of the tutorial's punches are in.
LobbyActivityRules.TUTORIAL_ATTRIBUTE = "TutorialHits"

-- How far below and above the floor the middle of a player's body still counts as in the field, in studs.
local FIELD_BELOW = 1
local FIELD_ABOVE = 12

-- Whether a body with its middle here is in the field of Punch-a-Pop (the whole left half of the island).
function LobbyActivityRules.inPopArea(position: Vector3): boolean
	local offset = position - ParkRules.center(Config.lobby)
	local size = Config.lobby.miniGameSize
	return math.abs(offset.X) <= size.X / 2
		and math.abs(offset.Z) <= size.Y / 2
		and offset.Y >= -FIELD_BELOW
		and offset.Y <= FIELD_ABOVE
end

-- How many pops are up at once for this many players in the field. None when nobody plays.
function LobbyActivityRules.popCount(players: number, holes: number): number
	if players <= 0 then
		return 0
	end
	local settings = Config.lobbyActivities
	return math.min(holes, settings.popMinTargets + settings.popTargetsPerPlayer * players)
end

-- How far along the waterfront a tutorial place is, from the middle of the island.
local function alongShore(place: number): number
	local settings = Config.lobbyActivities
	return settings.tutorialFirstZ + (place - 1) * settings.tutorialSpacing
end

-- The free tutorial place nearest to the middle of the waterfront (of two as near, the one closest to the spawn), or nil
-- when every place is taken.
function LobbyActivityRules.tutorialPlace(isFree: (place: number) -> boolean): number?
	local best: number? = nil
	local nearest = math.huge
	for place = Config.lobbyActivities.tutorialSlots, 1, -1 do
		local away = math.abs(alongShore(place))
		if away < nearest and isFree(place) then
			best, nearest = place, away
		end
	end
	return best
end

-- Where the player and the dummy of this tutorial place stand on the floor, facing each other. The dummy has the water
-- behind it.
function LobbyActivityRules.tutorialFrames(place: number): (CFrame, CFrame)
	local settings = Config.lobbyActivities
	local z = alongShore(place)
	local player = Config.lobby.center + Vector3.new(settings.tutorialSpawnX, 0, z)
	local dummy = Config.lobby.center + Vector3.new(settings.tutorialDummyX, 0, z)
	return CFrame.lookAt(player, dummy), CFrame.lookAt(dummy, player)
end

-- The coins each player gets for a dummy that fell, by user id. `last` is who hit it last, and `hits` when each player
-- hit it last. A fall long after the last hit is nobody's.
function LobbyActivityRules.dummyReward(
	rare: boolean,
	last: number,
	hits: { [number]: number },
	now: number
): { [number]: number }
	local settings = Config.lobbyActivities
	local paid: { [number]: number } = {}
	local lastAt = hits[last]
	if lastAt == nil or now - lastAt > settings.roamingCreditSeconds then
		return paid
	end
	if rare then
		for id, at in hits do
			if now - at <= settings.contributionSeconds then
				paid[id] = settings.rareHitCoins
			end
		end
		paid[last] = (paid[last] or 0) + settings.rareFinishCoins
	else
		paid[last] = settings.normalKnockOffCoins
	end
	return paid
end

return LobbyActivityRules
