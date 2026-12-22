--!strict

-- Every sound effect in the game, one line per moment (as in Bombastic). To swap a sound, change its `id`: the number in
-- the Roblox asset's web address, create.roblox.com/store/asset/<number>. An id of 0 means "no sound here". All of them
-- come from the free, licensed libraries in the Creator Store (Pro Sound Effects, APM Music and Roblox's own), so
-- nothing is copied from another game. The background music is in Config.music.
--
-- Where each one plays:
--   Whoosh       a glove shoots out (heard in the world: louder near it, quiet far away)
--   Boing        the spring snaps the glove back
--   Hit          a punch lands (louder for a bigger hit)
--   Clank        two gloves clash (the boing plays with it, as both gloves spring back)
--   Splash       someone lands in the water
--   TileWarning  a section of tiles starts to flash and shake before it falls
--   TileDrop     the section falls
--   Tick         each number of the 3-2-1 (only this player hears it, wherever they are)
--   Go           "GO!": the fight starts
--   Win          the winner's name shows
export type SpotName =
	"Whoosh"
	| "Boing"
	| "Hit"
	| "Clank"
	| "Splash"
	| "TileWarning"
	| "TileDrop"
	| "Tick"
	| "Go"
	| "Win"

export type Spot = {
	-- The Roblox asset number of the sound, and where it comes from. 0 = silent.
	id: number,
	source: string,
	-- 0 (silent) to 1 (full).
	volume: number,
	-- How fast it plays: 1 is normal, higher is quicker and higher pitched.
	speed: number,
	-- Each play is a little higher or lower, by up to this share (0.1 = 10%), so repeats do not sound robotic.
	pitchJitter: number,
	-- A safety limit on how many of this sound may play at the same moment.
	maxAtOnce: number,
	-- For sounds in the world: full volume within `nearStuds`, fading out until it is gone at `farStuds`. Both 0 for a
	-- sound that only this player hears, at the same volume wherever they are.
	nearStuds: number,
	farStuds: number,
}

type Spots = {
	Whoosh: Spot,
	Boing: Spot,
	Hit: Spot,
	Clank: Spot,
	Splash: Spot,
	TileWarning: Spot,
	TileDrop: Spot,
	Tick: Spot,
	Go: Spot,
	Win: Spot,
}

local spots: Spots = {
	Whoosh = {
		id = 9120729007,
		source = "Whoosh Heavy Punches 3, Pro Sound Effects",
		volume = 0.5,
		speed = 1.15,
		pitchJitter = 0.08,
		maxAtOnce = 8,
		nearStuds = 12,
		farStuds = 90,
	},
	Boing = {
		id = 72506831188173,
		source = "Bounce1, Roblox Resources",
		volume = 0.45,
		speed = 1,
		pitchJitter = 0.1,
		maxAtOnce = 8,
		nearStuds = 12,
		farStuds = 90,
	},
	Hit = {
		id = 9113576289,
		source = "Boxing Hits 18, Pro Sound Effects",
		volume = 0.8,
		speed = 1,
		pitchJitter = 0.06,
		maxAtOnce = 8,
		nearStuds = 20,
		farStuds = 160,
	},
	Clank = {
		id = 9116711303,
		source = "Metal Impacts Hard Clanking Hits 12, Pro Sound Effects",
		volume = 0.7,
		speed = 1,
		pitchJitter = 0.08,
		maxAtOnce = 4,
		nearStuds = 20,
		farStuds = 160,
	},
	Splash = {
		id = 9120585252,
		source = "Water Splash Big Water Splash Dive In 1, Pro Sound Effects",
		volume = 0.9,
		speed = 1,
		pitchJitter = 0.08,
		maxAtOnce = 6,
		nearStuds = 30,
		farStuds = 250,
	},
	TileWarning = {
		id = 9120963881,
		source = "Wood Splinter 1, Pro Sound Effects",
		volume = 0.8,
		speed = 1,
		pitchJitter = 0.05,
		maxAtOnce = 4,
		nearStuds = 40,
		farStuds = 220,
	},
	TileDrop = {
		id = 9118692384,
		source = "Rocks Movement 5, Pro Sound Effects",
		volume = 0.8,
		speed = 1,
		pitchJitter = 0.05,
		maxAtOnce = 4,
		nearStuds = 40,
		farStuds = 220,
	},
	Tick = {
		id = 9118628772,
		source = "Rock Impacts 10, Pro Sound Effects",
		volume = 0.6,
		speed = 1.4,
		pitchJitter = 0,
		maxAtOnce = 2,
		nearStuds = 0,
		farStuds = 0,
	},
	Go = {
		id = 9117264449,
		source = "Pealess Whistle Referee Tornado 635 3, Pro Sound Effects",
		volume = 0.6,
		speed = 1,
		pitchJitter = 0,
		maxAtOnce = 1,
		nearStuds = 0,
		farStuds = 0,
	},
	Win = {
		id = 94590027038118,
		source = "Victorious Journey Sting, APM Music",
		volume = 0.6,
		speed = 1,
		pitchJitter = 0,
		maxAtOnce = 1,
		nearStuds = 0,
		farStuds = 0,
	},
}

local SoundSpots = {}

-- Every sound, in the order of the list at the top.
function SoundSpots.all(): { Spot }
	return {
		spots.Whoosh,
		spots.Boing,
		spots.Hit,
		spots.Clank,
		spots.Splash,
		spots.TileWarning,
		spots.TileDrop,
		spots.Tick,
		spots.Go,
		spots.Win,
	}
end

function SoundSpots.of(name: SpotName): Spot
	return spots[name]
end

-- The address Roblox plays the sound from, or nil while the moment has no sound (id 0).
function SoundSpots.assetUrl(spot: Spot): string?
	if spot.id <= 0 then
		return nil
	end
	return `rbxassetid://{spot.id}`
end

-- Whether the sound is heard in the world (louder near it) rather than by this player alone.
function SoundSpots.inWorld(spot: Spot): boolean
	return spot.farStuds > 0
end

-- The playback speed for one play. `roll` is a random number from 0 to 1: 0.5 is the normal pitch, 0 the lowest, 1
-- the highest.
function SoundSpots.speed(spot: Spot, roll: number): number
	return spot.speed * (1 + (math.clamp(roll, 0, 1) * 2 - 1) * spot.pitchJitter)
end

-- Whether one more of this sound may start while `playingNow` of them are already playing.
function SoundSpots.mayStart(spot: Spot, playingNow: number): boolean
	return playingNow < spot.maxAtOnce
end

-- How loud a sound in the world is at this distance, as a share of its volume: full within `nearStuds`, then fading
-- (faster at first, like real sound) to nothing at `farStuds`. As points for the emitter's volume-over-distance curve.
function SoundSpots.falloff(spot: Spot): { [number]: number }
	local near, far = spot.nearStuds, math.max(spot.farStuds, spot.nearStuds + 1)
	local curve: { [number]: number } = { [0] = 1, [near] = 1 }
	local steps = 8
	for step = 1, steps do
		local share = step / steps
		curve[near + (far - near) * share] = (1 - share) ^ 2
	end
	return curve
end

return SoundSpots
