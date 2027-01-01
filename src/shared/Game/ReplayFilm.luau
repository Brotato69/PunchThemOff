--!strict

-- Makes the film of the knockout replay out of what a screen recorded (ReplayRecorder): which looks of the two players it
-- shows and when, where they are then, and how far out the glove is. Plain arithmetic, so it can be tested.
--
-- At the hit, the film brings them into step, because a screen never shows them that way. It draws its own player where
-- they are now, but the server hears of that a moment later; and it draws everyone else a moment after they were there. So
-- somebody who ran into a punch was already drawn a few studs further on when the word of the hit came, and in slow motion
-- the glove went right through them (seen in Studio on 31 Dec 2026). The server says where they stood when it hit them. So
-- at the hit the film shows them as they were drawn when they stood there, the puncher as they were drawn once the picture
-- had caught up with them, and the glove just as far out as it takes to touch them. They really were there, all of them:
-- the film only shows them at the same time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local GloveStop = require(ReplicatedStorage.Shared.Game.GloveStop)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local ReplayPose = require(ReplicatedStorage.Shared.Game.ReplayPose)
local ReplayRules = require(ReplicatedStorage.Shared.Game.ReplayRules)

local ReplayFilm = {}

-- How a glove is drawn (see GloveView).
export type Drawn = {
	middle: Vector3,
	way: Vector3,
	extension: number,
	gloveId: string,
	springId: string,
}

-- How a body looked at one moment: where each of its parts was (in the order of `parts`), and how its glove was drawn
-- (nil: it showed none).
export type Look = { places: { CFrame }, glove: Drawn? }

-- One body as it was seen: its parts, which of them is the root (its number), which are its own body parts that can be hit
-- (their numbers: not the root, and nothing it wears), how they hang on each other, and how it looked at each of `times`
-- (os.clock(), oldest first).
export type Track = {
	body: Model,
	parts: { BasePart },
	root: number,
	solid: { number },
	links: { ReplayPose.Link },
	times: { number },
	looks: { Look },
}

-- A part of the platform as it was at the hit.
export type Piece = { part: BasePart, cframe: CFrame, color: Color3, transparency: number }

-- The last punch that hit this player: when their screen heard of it, who threw it, where the glove touched them, where
-- the middle of their body was then, which way the glove went and how much damage they had after it (all as the server
-- says).
export type Hit = {
	at: number,
	by: number,
	point: Vector3,
	place: Vector3,
	way: Vector3,
	damage: number,
	victim: Track,
	puncher: Track,
	platform: { Piece },
	-- When the middle of their body reached the water on this screen, and where. Nil while it has not.
	landedAt: number?,
	landing: Vector3?,
}

-- One of the two players in the film: the looks it shows of them (their numbers), which moment each of those is (see
-- ReplayRules), and where the middle of their body is then.
export type Role = { track: Track, looks: { number }, moments: { number }, middles: { Vector3 } }

export type Film = {
	hit: Hit,
	plan: ReplayRules.Plan,
	victim: Role,
	puncher: Role,
	-- Where the glove touches the player at the hit, and how far out it is at a moment.
	point: Vector3,
	extensionAt: (moment: number) -> number,
}

-- (Somebody who stood still was at the same place all the time, and somebody who runs around comes by twice. So the later
-- look counts: every second before it is as bad as being this many studs away.)
local OLDER = 1
-- How far a body still goes sideways at most once it is in the water, in studs.
local HELD_AFTER = 1.5
-- The parts a glove lands on in the film when it gets to one of them: a hand that swings along as they run is two studs
-- in front of the rest, and a glove that stops there seems to hit the air.
local FIRM: { [string]: true } = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	Torso = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
}

local function middleOf(track: Track, look: number): Vector3
	return track.looks[look].places[track.root].Position
end

-- Where the middle of a player's body is at a moment of the film.
function ReplayFilm.middleAt(role: Role, moment: number): Vector3
	local from, to, share = ReplayRules.around(role.moments, moment)
	return role.middles[from]:Lerp(role.middles[to], share)
end

-- How low and how high the body of a player reaches at a moment of the film, without what they wear.
function ReplayFilm.reachAt(role: Role, moment: number): (number, number)
	local track = role.track
	local nearest = ReplayRules.around(role.moments, moment)
	local places = track.looks[role.looks[nearest]].places
	local middle = places[track.root].Position.Y
	local lowest, highest = middle, middle
	for _, index in track.solid do
		local place = places[index]
		local bottom = ReplayRules.bottom(place, track.parts[index].Size)
		lowest = math.min(lowest, bottom)
		highest = math.max(highest, 2 * place.Position.Y - bottom)
	end
	local moved = ReplayFilm.middleAt(role, moment).Y - middle
	return lowest + moved, highest + moved
end

-- Where a glove that is drawn like this is held, looking the way it goes.
function ReplayFilm.held(drawn: Drawn): CFrame
	local at = PunchRules.heldPosition(drawn.middle, drawn.way, Config.glove)
	return CFrame.lookAt(at, at + drawn.way)
end

-- Where a player holds their glove at a moment of the film, looking the way it goes, and how far out it was drawn. Nil when
-- they showed none then.
function ReplayFilm.gloveAt(role: Role, moment: number): (CFrame?, number)
	local track = role.track
	local from, to, share = ReplayRules.around(role.moments, moment)
	local first, second = role.looks[from], role.looks[to]
	local one, other = track.looks[first].glove, track.looks[second].glove
	if one == nil or other == nil then
		return nil, 0
	end
	-- (It goes along with the body, whose way through the film is a little different.)
	local was = middleOf(track, first):Lerp(middleOf(track, second), share)
	return ReplayFilm.held(one):Lerp(ReplayFilm.held(other), share) + (ReplayFilm.middleAt(role, moment) - was),
		one.extension + (other.extension - one.extension) * share
end

-- How the film shows the player at the hit: the look it shows (its number), what to add to where that has them, so they
-- are right where the server hit them, and where the glove touches them. `held` is the glove that does it (nil: not seen).
local function meet(hit: Hit, held: CFrame?, settings: Config.KnockoutReplaySettings): (number, Vector3, Vector3)
	local track, glove = hit.victim, Config.glove
	local met, least = 1, math.huge
	for look = #track.times, 1, -1 do
		local before = hit.at - track.times[look]
		if before > settings.aheadSeconds then
			break
		end
		local away = (middleOf(track, look) - hit.place).Magnitude + before * OLDER
		if before >= 0 and away < least then
			met, least = look, away
		end
	end
	local offset = hit.place - middleOf(track, met)
	if held == nil then
		return met, offset, hit.point
	end
	-- A punch also hits somebody who was in its way only just before (Config.glove.lagForgiveness). As on the server, the
	-- last look in which the glove touches them counts.
	local reach = held.Position + held.LookVector * glove.reach
	local function touched(boxes: { AdaptiveHitboxes.Box }): Vector3?
		local radius = glove.hitRadius + glove.bodyContactTolerance
		return AdaptiveHitboxes.firstContact(held.Position, reach, { AdaptiveHitboxes.snapshot(boxes) }, radius)
	end
	for look = met, 1, -1 do
		if track.times[met] - track.times[look] > glove.lagForgiveness then
			break
		end
		local all: { AdaptiveHitboxes.Box } = {}
		local firm: { AdaptiveHitboxes.Box } = {}
		for _, number in track.solid do
			local part = track.parts[number]
			local box = { frame = track.looks[look].places[number] + offset, size = part.Size }
			table.insert(all, box)
			if FIRM[part.Name] then
				table.insert(firm, box)
			end
		end
		local point = touched(all)
		if point ~= nil then
			return look, offset, touched(firm) or point
		end
	end
	return met, offset, hit.point
end

-- How far out the glove that hits them is, moment by moment: it is on its way as in every punch, touches them at the hit,
-- and then never passes them (GloveStop).
local function reaching(held: CFrame, point: Vector3, victim: Role): (moment: number) -> number
	local glove = Config.glove
	local way = held.LookVector
	local stop = GloveStop.new(held.Position, way, point, ReplayFilm.middleAt(victim, 0), glove, Config.effects)
	-- How long a glove is on its way before it is that far out (see PunchRules.extension).
	local under = glove.extendTime * (1 - math.sqrt(1 - math.min(stop.extension / glove.reach, 1)))
	return function(moment: number): number
		local extension = PunchRules.extension(moment + under, glove)
		if moment <= 0 then
			return extension
		end
		return math.min(extension, GloveStop.limit(stop, way, ReplayFilm.middleAt(victim, moment)))
	end
end

-- Makes the film of a punch that threw the player into the water. The server says they went in at `landed`. Nil when it
-- was not seen well enough to show, and then what is wrong with it.
function ReplayFilm.make(hit: Hit, landed: Vector3, settings: Config.KnockoutReplaySettings): (Film?, string?)
	local seen, other = hit.victim, hit.puncher
	if #seen.times == 0 or #other.times == 0 then
		return nil, "one of the players was not seen"
	end

	-- The puncher, a moment later than they were drawn.
	local punchedAt = hit.at + Config.glove.drawnLateSeconds
	local puncher: Role = { track = other, looks = {}, moments = {}, middles = {} }
	for look, time in other.times do
		puncher.looks[look] = look
		puncher.moments[look] = time - punchedAt
		puncher.middles[look] = middleOf(other, look)
	end
	puncher.middles = ReplayPose.smooth(puncher.moments, puncher.middles, settings.smoothSeconds)
	local held = ReplayFilm.gloveAt(puncher, 0)

	-- The player who was hit.
	local places: { Vector3 } = {}
	for look in seen.times do
		places[look] = middleOf(seen, look)
	end
	local takeoff = ReplayRules.takeoff(seen.times, places, hit, settings)
	local met, offset, point = meet(hit, held, settings)
	local metAt = seen.times[met]
	local landedAt, landing = hit.landedAt, hit.landing
	local fault = ReplayRules.fault({
		victim = seen.times,
		metAt = metAt,
		puncher = other.times,
		punchedAt = punchedAt,
		takeoff = takeoff,
		landedAt = landedAt,
		landingGap = if landing ~= nil then (landing - landed).Magnitude else math.huge,
		flown = (landed - hit.point).Magnitude,
	}, settings)
	if fault ~= nil or landedAt == nil then
		return nil, fault
	end
	local looks, moments = ReplayRules.shown(seen.times, metAt, takeoff)
	local middles: { Vector3 } = {}
	for index, look in looks do
		middles[index] = places[look] + (if moments[index] <= 0 then offset else Vector3.zero)
	end
	local victim: Role = {
		track = seen,
		looks = looks,
		moments = moments,
		middles = ReplayPose.smooth(moments, middles, settings.smoothSeconds),
	}
	-- The water holds a body where it goes in. (In a match nobody sees that it does not: Roblox's water is only there to
	-- look at.)
	local flight = ReplayRules.momentOf(landedAt, takeoff)
	local entry = ReplayFilm.middleAt(victim, flight)
	for index, moment in moments do
		if moment > flight then
			local on = victim.middles[index] - entry
			local sideways = Vector3.new(on.X, 0, on.Z)
			victim.middles[index] = entry
				+ sideways * HELD_AFTER / (HELD_AFTER + sideways.Magnitude)
				+ Vector3.yAxis * on.Y
		end
	end

	return {
		hit = hit,
		plan = ReplayRules.plan(math.min(metAt - seen.times[1], punchedAt - other.times[1]), flight, settings),
		victim = victim,
		puncher = puncher,
		point = point,
		extensionAt = if held ~= nil
			then reaching(held, point, victim)
			else function(): number
				return 0
			end,
	},
		nil
end

return ReplayFilm
