--!strict

-- The rules of what players do in the lobby: who stands in the field of Punch-a-Pop and how many pops that brings up,
-- where the places for the tutorial are, where a dummy may hop, and who is paid for knocking one off. The server owns the rounds,
-- the hits and the rewards. Plain arithmetic, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)
local ParkRules = require(script.Parent.ParkRules)

local LobbyActivityRules = {}

-- A player who has a training dummy of their own carries this: how many of the tutorial's punches are in.
LobbyActivityRules.TUTORIAL_ATTRIBUTE = "TutorialHits"

-- How far to the left of their training dummy a new player's camera looks, in degrees: enough to see the dummy next to
-- the character, while walking forward still leads to it.
LobbyActivityRules.TUTORIAL_TURN = 18

-- How far behind a new player their camera hangs at most, and how much room their view needs beside it, in studs.
local VIEW_LENGTH = 14
local VIEW_ROOM = 5

-- How much room a hopping dummy leaves the others, in studs. One that is closer than that already (somebody punched it
-- there) may come this much closer still, so a hop straight away from the other counts as leaving it room.
local DUMMY_ROOM = 3
local DUMMY_SLACK = 0.1

-- How far below and above the floor the middle of a player's body still counts as in the field, in studs.
local FIELD_BELOW = 1
local FIELD_ABOVE = 12

-- How much later than planned a next round of Punch-a-Pop can reach a player's screen, in seconds (the server looks a few
-- times a second, and then the message travels).
local NEXT_ROUND_LATE = 0.75

-- What the ids of the hopping dummies start with.
local HOPPING_ID = "LobbyDummy_"

-- The id of a player's training dummy (see Damages.bodyId).
function LobbyActivityRules.trainingDummyId(userId: number): string
	return `Tutorial_{userId}`
end

-- The id of the hopping dummy with this place on the list.
function LobbyActivityRules.hoppingDummyId(slot: number): string
	return `{HOPPING_ID}{slot}`
end

-- Whether a player who is in the lobby may punch the body with this id: their own training dummy, or a hopping one.
function LobbyActivityRules.mayPunch(userId: number, bodyId: string): boolean
	return bodyId == LobbyActivityRules.trainingDummyId(userId) or string.sub(bodyId, 1, #HOPPING_ID) == HOPPING_ID
end

-- How far a spot is from the straight line between two others, seen from above, in studs.
local function awayFromLine(spot: Vector3, from: Vector3, to: Vector3): number
	local flat = Vector3.new(1, 0, 1)
	local line = (to - from) * flat
	local offset = (spot - from) * flat
	local length = line:Dot(line)
	local along = if length > 0 then math.clamp(offset:Dot(line) / length, 0, 1) else 0
	return (offset - line * along).Magnitude
end

-- Whether a body with its middle here is in the field of Punch-a-Pop (the whole left half of the island).
function LobbyActivityRules.inPopArea(position: Vector3): boolean
	local offset = position - ParkRules.center(Config.lobby)
	local size = Config.lobby.miniGameSize
	return math.abs(offset.X) <= size.X / 2
		and math.abs(offset.Z) <= size.Y / 2
		and offset.Y >= -FIELD_BELOW
		and offset.Y <= FIELD_ABOVE
end

-- Whether the next round of a player who stands here, this many seconds after their last one, is about to start by
-- itself: they are still in the field, and the pause is not over yet.
function LobbyActivityRules.nextRoundComing(position: Vector3, seconds: number): boolean
	return seconds < Config.lobbyActivities.popRestartSeconds + NEXT_ROUND_LATE
		and LobbyActivityRules.inPopArea(position)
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

-- Whether a spot on the floor is in the view of a new player who stands here, at their training dummy: on the line to
-- where their camera hangs (see TutorialView), or close beside it.
function LobbyActivityRules.inTutorialView(player: Vector3, spot: Vector3): boolean
	local facing = LobbyActivityRules.tutorialFrames(1).Rotation
	local line = (facing * CFrame.Angles(0, math.rad(LobbyActivityRules.TUTORIAL_TURN), 0)).LookVector * -VIEW_LENGTH
	return awayFromLine(spot, player, player + line) < VIEW_ROOM
end

-- How close together two straight paths come, seen from above, in studs. A path can also be a single spot.
local function pathsApart(from: Vector3, to: Vector3, otherFrom: Vector3, otherTo: Vector3): number
	-- Above zero on one side of the line from `a` to `b`, below zero on the other side.
	local function side(a: Vector3, b: Vector3, spot: Vector3): number
		return (b.X - a.X) * (spot.Z - a.Z) - (b.Z - a.Z) * (spot.X - a.X)
	end
	if
		side(from, to, otherFrom) * side(from, to, otherTo) < 0
		and side(otherFrom, otherTo, from) * side(otherFrom, otherTo, to) < 0
	then
		return 0
	end
	return math.min(
		awayFromLine(from, otherFrom, otherTo),
		awayFromLine(to, otherFrom, otherTo),
		awayFromLine(otherFrom, from, to),
		awayFromLine(otherTo, from, to)
	)
end

-- Whether a dummy that hops from one spot to another (or appears on `to`, without a `from`) leaves another dummy its
-- room. That one is on its way from `otherFrom` to `otherTo`, or stands still when they are the same. The whole paths
-- count, whenever each of them is where. A dummy that is too close already may only go away from the other.
function LobbyActivityRules.leavesRoom(from: Vector3?, to: Vector3, otherFrom: Vector3, otherTo: Vector3): boolean
	if from == nil then
		return awayFromLine(to, otherFrom, otherTo) >= DUMMY_ROOM
	end
	local now = awayFromLine(from, otherFrom, otherTo)
	return pathsApart(from, to, otherFrom, otherTo) >= math.min(DUMMY_ROOM, now - DUMMY_SLACK)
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
