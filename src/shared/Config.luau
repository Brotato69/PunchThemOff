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

-- Things that only exist while testing in Studio.
export type DevSettings = {
	-- A practice dummy in the middle of the arena to punch when testing alone (until the tutorial dummy of stage 4).
	practiceDummy: boolean,
}

local dev: DevSettings = {
	practiceDummy = true,
}

local damage: DamageSettings = {
	perPunch = 20,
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
	match = match,
	testRespawnDelay = testRespawnDelay,
	dev = dev,
}
