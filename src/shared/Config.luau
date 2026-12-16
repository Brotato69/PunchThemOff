--!strict

-- Every number you can tune lives here, so the game can be tuned while playing without hunting through the code.
-- These are starting values from the design document, not final answers.

export type ArenaSettings = {
	-- Where the middle of the platform's top surface is.
	center: Vector3,
	-- How far it is across the platform, from one flat side to the opposite one, in studs.
	across: number,
	-- How many rings of tiles the octagon has, from the middle outwards. The middle ring is one octagon cut into 8
	-- wedges; every other ring is a band of 8 tiles, one per side.
	rings: number,
	-- How thick each tile is, in studs.
	tileThickness: number,
	-- How far above the water the top of the platform floats, in studs.
	heightAboveWater: number,
	-- How far in from the outer edge the start spots are, in studs.
	startSpotInset: number,
	-- How many start spots there are around the rim (one per side of the octagon).
	startSpots: number,
	-- The water around the platform: how far it reaches from the middle in every direction, and how deep it is.
	waterRadius: number,
	waterDepth: number,
}

export type GloveSettings = {
	-- How far the glove reaches, in studs.
	reach: number,
	-- How long the glove takes to shoot out, and to spring back, in seconds.
	extendTime: number,
	retractTime: number,
	-- How much late a hit may arrive and still count, to make up for lag, in seconds. The server checks the glove
	-- against where the other players were this long ago, as well as where they are now.
	lagForgiveness: number,
	-- How much earlier than the glove is back a new punch may be asked for, in seconds, so a player pressing right
	-- away is not refused because their message arrived a moment early.
	startSlack: number,
	-- How far in front of the body the glove is held when it is not punching, in studs.
	heldDistance: number,
	-- How high above the middle of the body (HumanoidRootPart) the glove is held, in studs.
	heldHeight: number,
	-- How big the glove is for hits (its radius), and how wide a body is (also a radius), in studs.
	hitRadius: number,
	bodyRadius: number,
	-- How far below and above the middle of a body the glove still hits, in studs (legs and head).
	bodyBelow: number,
	bodyAbove: number,
}

export type DamageSettings = {
	-- How much damage percentage one punch adds.
	perPunch: number,
	-- After standing up, how long a player cannot be hit, in seconds.
	protectionAfterStandingUp: number,
}

-- How hard a punch throws the player it hits. The throw is a speed, in studs per second: straight up, and sideways
-- along the punch. The sideways part depends on the damage the player has after the hit (as in Smash), so the punch
-- that takes a player to 100% is the one that throws them off.
export type KnockbackSettings = {
	-- How fast a hit throws upwards. The same at any damage, so a damaged player flies further but not longer.
	up: number,
	-- How fast a hit throws sideways when the player has 0% and 100% damage after it.
	side: number,
	sideAt100: number,
	-- How the sideways throw grows between those two: 1 grows evenly, higher grows slowly at first and steeply near
	-- 100%. Past 100% it keeps growing.
	growth: number,
}

-- How long a player stays down after a hit, before getting back up.
export type KnockdownSettings = {
	-- At least this long after the last hit, in seconds.
	minDownSeconds: number,
	-- Lying still on the floor for this long, in seconds. A body moving slower than `stillSpeed` (studs per second)
	-- counts as lying still.
	lieSeconds: number,
	stillSpeed: number,
	-- Never longer than this after the last hit (for a body that keeps sliding or twitching), as long as it is over
	-- the floor, in seconds.
	maxDownSeconds: number,
	-- How often the server looks at a body that is down, in seconds.
	checkSeconds: number,
}

-- How a limp body behaves (taken from Bombastic).
export type RagdollSettings = {
	-- How far a limp joint can bend, and twist, before it stops, in degrees.
	jointConeDegrees: number,
	jointTwistDegrees: number,
	-- Getting back up: the body glides upright onto the floor under it in this many seconds, and is let go this many
	-- studs above it. The floor is looked for this far below the body, in studs.
	standUpSeconds: number,
	floorGap: number,
	standUpFloorReach: number,
	-- A body counts as over the floor when there is floor this far below its legs, in studs.
	landedReach: number,
	-- After standing up, the body cannot fall over stiffly for this long, in seconds. That covers the moment the
	-- player's computer takes control of the character again.
	settleSeconds: number,
}

export type MatchSettings = {
	minPlayers: number,
	maxPlayers: number,
	-- The lobby countdown before a match starts, in seconds.
	lobbyCountdown: number,
	-- How long the winner's name stays on screen, in seconds.
	winnerShownFor: number,
}

local arena: ArenaSettings = {
	center = Vector3.new(0, 20, 0),
	across = 65,
	rings = 3,
	tileThickness = 2,
	heightAboveWater = 8,
	startSpotInset = 4,
	startSpots = 8,
	waterRadius = 512,
	waterDepth = 24,
}

local glove: GloveSettings = {
	reach = 8,
	extendTime = 0.25,
	retractTime = 0.25,
	lagForgiveness = 0.1,
	startSlack = 0.1,
	heldDistance = 2,
	heldHeight = 0.5,
	hitRadius = 1,
	bodyRadius = 1.5,
	bodyBelow = 3,
	bodyAbove = 2.5,
}

-- With 33% per punch: the first punch throws about 9 studs, the second about 18, and the third (99%) throws a player
-- off the platform from almost anywhere (the middle is 32 studs from the edge). Distances include the slide after
-- landing.
local knockback: KnockbackSettings = {
	up = 28,
	side = 5,
	sideAt100 = 82,
	growth = 2.5,
}

local knockdown: KnockdownSettings = {
	minDownSeconds = 0.6,
	lieSeconds = 0.2,
	stillSpeed = 3,
	maxDownSeconds = 3,
	checkSeconds = 0.05,
}

local ragdoll: RagdollSettings = {
	jointConeDegrees = 60,
	jointTwistDegrees = 45,
	standUpSeconds = 0.2,
	floorGap = 0.3,
	standUpFloorReach = 6,
	landedReach = 3,
	settleSeconds = 1,
}

-- Things that only exist while testing in Studio.
export type DevSettings = {
	-- A practice dummy in the middle of the arena to punch when testing alone (until the tutorial dummy of stage 4).
	practiceDummy: boolean,
}

local dev: DevSettings = {
	practiceDummy = true,
}

local damage: DamageSettings = {
	-- Three punches take a player to 99%.
	perPunch = 33,
	protectionAfterStandingUp = 0.5,
}

local match: MatchSettings = {
	minPlayers = 2,
	maxPlayers = 8,
	lobbyCountdown = 15,
	winnerShownFor = 3,
}

-- Stage 1 test mode: until the lobby and match flow exist (stage 4), a player who lands in the water comes back on a
-- start spot after this many seconds, so the arena can be tried out alone.
local testRespawnDelay = 3

return {
	arena = arena,
	glove = glove,
	damage = damage,
	knockback = knockback,
	knockdown = knockdown,
	ragdoll = ragdoll,
	match = match,
	testRespawnDelay = testRespawnDelay,
	dev = dev,
}
