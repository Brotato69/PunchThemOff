--!strict

-- When the arena's tiles fall during a fight, worked out as a plain list, so the schedule can be tested without a
-- running game (the server's TileFall carries it out).
--
-- Nothing falls in the opening (Config.tiles.firstFallAt seconds). Then the outer ring falls in sections of neighbouring
-- tiles, one section at a time, then the middle ring the same way, and last the centre pieces one at a time until none
-- are left, so every fight ends. Where the sections start and the order they fall in are random each match, so nobody
-- can learn one safe spot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.Game.ArenaLayout)
local Config = require(ReplicatedStorage.Shared.Config)

local TileSchedule = {}

-- Set on a tile (by the server) while it is about to fall: the server time (workspace:GetServerTimeNow()) when it drops.
-- Every screen makes it flash and shake until then.
TileSchedule.FALLS_AT_ATTRIBUTE = "FallsAt"
-- Set on a tile (by the server) once it has dropped: the server time when it did. It holds nobody up any more, and every
-- screen lets it sink into the water.
TileSchedule.DROPPED_ATTRIBUTE = "Dropped"

export type Step = {
	-- Seconds after "GO!" when these tiles drop. Their warning starts Config.tiles.warnSeconds earlier.
	at: number,
	tiles: { string },
}

-- Shuffles `list` in place with `random`.
local function shuffle<T>(list: { T }, random: Random)
	for index = #list, 2, -1 do
		local other = random:NextInteger(1, index)
		list[index], list[other] = list[other], list[index]
	end
end

-- One band ring cut into sections of `size` neighbouring tiles, starting from a random side, in a random order.
local function bandSections(ring: number, size: number, random: Random): { { string } }
	local sides = ArenaLayout.SIDES
	local offset = random:NextInteger(0, size - 1)
	local sections: { { string } } = {}
	for first = 0, sides - 1, size do
		local section: { string } = {}
		for index = first, math.min(first + size, sides) - 1 do
			table.insert(section, ArenaLayout.tileId(ring, (index + offset) % sides + 1))
		end
		table.insert(sections, section)
	end
	shuffle(sections, random)
	return sections
end

-- The whole schedule for one fight on an arena of `rings` rings (ring 1 is the outer rim, the last ring the centre), in
-- the order the tiles drop.
function TileSchedule.build(rings: number, settings: Config.TileSettings, random: Random): { Step }
	local steps: { Step } = {}
	local at = settings.firstFallAt
	for ring = 1, rings - 1 do
		for _, section in bandSections(ring, settings.sectionSize, random) do
			table.insert(steps, { at = at, tiles = section })
			at += settings.sectionEvery
		end
	end
	local centre: { string } = {}
	for side = 1, ArenaLayout.SIDES do
		table.insert(centre, ArenaLayout.tileId(rings, side))
	end
	shuffle(centre, random)
	for _, id in centre do
		table.insert(steps, { at = at, tiles = { id } })
		at += settings.centreEvery
	end
	return steps
end

export type Event = {
	-- Seconds after "GO!".
	at: number,
	-- "Warn": the tiles start to flash and shake. "Drop": they fall.
	kind: "Warn" | "Drop",
	-- When the tiles drop, in seconds after "GO!".
	dropsAt: number,
	tiles: { string },
}

-- Every warning and every drop of a schedule, in the order they happen (a drop first when both are at the same moment).
-- Each warning starts `warnSeconds` before its drop, but never before "GO!".
function TileSchedule.events(steps: { Step }, warnSeconds: number): { Event }
	local events: { Event } = {}
	for _, step in steps do
		local warn: Event =
			{ at = math.max(0, step.at - warnSeconds), kind = "Warn", dropsAt = step.at, tiles = step.tiles }
		local drop: Event = { at = step.at, kind = "Drop", dropsAt = step.at, tiles = step.tiles }
		table.insert(events, warn)
		table.insert(events, drop)
	end
	table.sort(events, function(a: Event, b: Event): boolean
		if a.at ~= b.at then
			return a.at < b.at
		end
		return a.kind == "Drop" and b.kind == "Warn"
	end)
	return events
end

return TileSchedule
