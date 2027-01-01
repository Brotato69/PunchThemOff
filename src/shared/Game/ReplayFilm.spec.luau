--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local HitPop = require(ReplicatedStorage.Shared.Game.HitPop)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local ReplayFilm = require(script.Parent.ReplayFilm)

local afterEach = JestGlobals.afterEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local glove = Config.glove
local settings = Config.knockoutReplay
local HIT = 100
local WAY = Vector3.xAxis
local GRAVITY = 196.2
local RUN = 16
local RADIUS = glove.hitRadius + glove.bodyContactTolerance

local made: { Instance } = {}

afterEach(function()
	for _, item in made do
		item:Destroy()
	end
	table.clear(made)
end)

-- A body of a root, a chest, a head, two arms, a hand and two legs that looks this way, with its middle at 0.
local BODY: { { name: string, at: Vector3, size: Vector3 } } = {
	{ name = "HumanoidRootPart", at = Vector3.zero, size = Vector3.new(2, 2, 1) },
	{ name = "UpperTorso", at = Vector3.zero, size = Vector3.new(2, 2, 1) },
	{ name = "Head", at = Vector3.new(0, 1.6, 0), size = Vector3.new(1.2, 1.2, 1.2) },
	{ name = "LeftUpperArm", at = Vector3.new(-1.5, 0, 0), size = Vector3.new(1, 2, 1) },
	{ name = "RightUpperArm", at = Vector3.new(1.5, 0, 0), size = Vector3.new(1, 2, 1) },
	{ name = "LeftUpperLeg", at = Vector3.new(-0.5, -2, 0), size = Vector3.new(1, 2, 1) },
	{ name = "RightUpperLeg", at = Vector3.new(0.5, -2, 0), size = Vector3.new(1, 2, 1) },
	{ name = "RightHand", at = Vector3.new(1.9, 0, 0), size = Vector3.new(0.6, 0.6, 0.6) },
}
local HAND = 8

local function newTrack(): ReplayFilm.Track
	local body = Instance.new("Model")
	table.insert(made, body)
	local parts: { BasePart } = {}
	for index, piece in BODY do
		local part = Instance.new("Part")
		part.Name = piece.name
		part.Size = piece.size
		part.Anchored = true
		part.Parent = body
		parts[index] = part
	end
	return { body = body, parts = parts, root = 1, solid = { 2, 3, 4, 5, 6, 7, 8 }, links = {}, times = {}, looks = {} }
end

-- `swing`: how far the hand is in front of the body.
local function placesAt(middle: Vector3, facing: Vector3, swing: number?): { CFrame }
	local places: { CFrame } = {}
	for index, piece in BODY do
		places[index] = CFrame.lookAt(middle, middle + facing) * CFrame.new(piece.at)
	end
	places[HAND] += facing * (swing or 0)
	return places
end

local function snapshotAt(middle: Vector3, facing: Vector3, swing: number?): AdaptiveHitboxes.Snapshot
	local boxes: { AdaptiveHitboxes.Box } = {}
	for index, place in placesAt(middle, facing, swing) do
		if index > 1 then
			table.insert(boxes, { frame = place, size = BODY[index].size })
		end
	end
	return AdaptiveHitboxes.snapshot(boxes)
end

-- A knockout as the screen of the player who was hit recorded it, `fps` times a second. The puncher stands at 0, 20, 0 (or
-- runs, by `puncher` studs a second) and punches along +X. The server hit the player when they were at `at`, running by
-- `run` studs a second, and has them this much later than their own screen (`ahead`).
type Fight = {
	fps: number?,
	at: Vector3,
	run: Vector3?,
	puncher: Vector3?,
	ahead: number?,
	damage: number?,
	gloveSeen: boolean?,
	swing: number?,
}

local function record(fight: Fight): (ReplayFilm.Hit, Vector3)
	local run, chase = fight.run or Vector3.zero, fight.puncher or Vector3.zero
	local ahead = fight.ahead or 0.25
	local damage = fight.damage or 99
	local facing = if run.Magnitude > 0 then run.Unit else -WAY
	local start = Vector3.new(0, 20, 0)
	local held = PunchRules.heldPosition(start, WAY, glove)

	-- As the server does it: the newest place they were at that the glove touches.
	local point = fight.at
	for back = 0, 6 do
		local body = snapshotAt(fight.at - run * back / 60, facing, fight.swing)
		local touched = AdaptiveHitboxes.firstContact(held, held + WAY * glove.reach, { body }, RADIUS)
		if touched ~= nil then
			point = touched
			break
		end
	end
	local out = (point - held):Dot(WAY) - glove.hitRadius
	local under = glove.extendTime * (1 - math.sqrt(1 - math.clamp(out / glove.reach, 0, 1)))

	-- What their screen draws: themselves where they are, popping away when it hears of the hit (unless they are drawn too
	-- far from there), and then flying as Roblox shows it, 0.2 seconds late. (The server lets somebody who runs fly from
	-- the newest place it has heard of, which is that much further on.)
	local impulse = KnockRules.impulse(WAY, damage, Config.knockback)
	local drawn = fight.at + run * ahead
	local pop = HitPop.move(drawn, fight.at, impulse, GRAVITY, Config.effects) or Vector3.zero
	local function flown(seconds: number): Vector3
		return fight.at + run * 0.2 + impulse * seconds - Vector3.yAxis * GRAVITY / 2 * seconds * seconds
	end
	local victim, puncher = newTrack(), newTrack()
	local landedAt: number? = nil
	local landing: Vector3? = nil
	local fps = fight.fps or 60
	for frame = math.ceil(-1.05 * fps), fps do
		local since = (frame - 0.5) / fps
		local middle: Vector3
		if since <= 0 then
			middle = drawn + run * since
		elseif since < 0.24 then
			middle = drawn + pop * HitPop.share(since, Config.effects)
		else
			middle = flown(since - 0.2 + 0.03)
		end
		table.insert(victim.times, HIT + since)
		table.insert(victim.looks, { places = placesAt(middle, facing, fight.swing), glove = nil })
		if landedAt == nil and since > 0 and middle.Y < 12 then
			landedAt, landing = HIT + since, Vector3.new(middle.X, 12, middle.Z)
		end
		local stands = start + chase * (since - glove.drawnLateSeconds)
		table.insert(puncher.times, HIT + since)
		table.insert(puncher.looks, {
			places = placesAt(stands, WAY),
			glove = if fight.gloveSeen == false
				then nil
				else {
					middle = stands,
					way = WAY,
					extension = PunchRules.extension(since + under, glove),
					gloveId = "Red",
					springId = "Zigzag",
				},
		})
	end
	assert(landing ~= nil, "they fall into the water")
	return {
		at = HIT,
		by = 1,
		point = point,
		place = fight.at,
		way = WAY,
		damage = damage,
		victim = victim,
		puncher = puncher,
		platform = {},
		landedAt = landedAt,
		landing = landing,
	},
		landing
end

local function filmOf(fight: Fight): ReplayFilm.Film
	local hit, landing = record(fight)
	local film, fault = ReplayFilm.make(hit, landing, settings)
	assert(film ~= nil, `there is a film ({fault})`)
	return film
end

-- Where the middle of the glove is at a moment.
local function gloveAt(film: ReplayFilm.Film, moment: number): Vector3
	local held = ReplayFilm.gloveAt(film.puncher, moment)
	assert(held ~= nil, "the glove shows")
	return held.Position + held.LookVector * film.extensionAt(moment)
end

-- How far the glove is from the nearest part of the player, less than 0 when it is pressed into it.
local function gapAt(film: ReplayFilm.Film, moment: number, facing: Vector3): number
	local at = gloveAt(film, moment)
	local nearest = math.huge
	for _, box in snapshotAt(ReplayFilm.middleAt(film.victim, moment), facing).boxes do
		local inside = box.frame:PointToObjectSpace(at)
		local half = box.size / 2
		local reached = inside:Max(-half):Min(half)
		nearest = math.min(nearest, (inside - reached).Magnitude)
	end
	return nearest - glove.hitRadius
end

local AHEAD = Vector3.new(6.5, 20, 0)
local FIGHTS: { { name: string, fight: Fight, facing: Vector3 } } = {
	{ name = "stands still", fight = { at = AHEAD }, facing = -WAY },
	{ name = "runs into the punch", fight = { at = AHEAD, run = -WAY * RUN }, facing = -WAY },
	{ name = "runs away from it", fight = { at = AHEAD + WAY * 2.5, run = WAY * RUN }, facing = WAY },
	{
		name = "runs across",
		fight = { at = AHEAD + Vector3.zAxis * 0.5, run = Vector3.zAxis * RUN },
		facing = Vector3.zAxis,
	},
	{
		name = "runs into the punch of somebody who runs too, on a slow connection",
		fight = { at = AHEAD, run = -WAY * RUN, puncher = WAY * RUN, ahead = 0.4 },
		facing = -WAY,
	},
	{
		name = "runs into it on a very slow connection and a slow phone",
		fight = { at = AHEAD, run = -WAY * RUN, ahead = 0.65, fps = 20 },
		facing = -WAY,
	},
	{ name = "stands still and is only pushed off", fight = { at = AHEAD, damage = 33 }, facing = -WAY },
	{
		name = "runs into it and is only pushed off",
		fight = { at = AHEAD, run = -WAY * RUN, damage = 33 },
		facing = -WAY,
	},
}

describe("ReplayFilm", function()
	it("shows the player where the server hit them, with the glove against them", function()
		for _, case in FIGHTS do
			local film = filmOf(case.fight)
			local off = (ReplayFilm.middleAt(film.victim, 0) - case.fight.at).Magnitude
			local gap = gapAt(film, 0, case.facing)
			expect(`{case.name}: {off < 0.01} {gap < 0.1 and gap > -0.6}`).toBe(`{case.name}: true true`)
			expect((film.point - film.hit.point).Magnitude < 0.5).toBe(true)
		end
	end)

	it("never lets the glove go through them", function()
		for _, case in FIGHTS do
			local film = filmOf(case.fight)
			local worst = math.huge
			for step = -30, 45 do
				local moment = step / 100
				local front = (ReplayFilm.middleAt(film.victim, moment) - gloveAt(film, moment)):Dot(WAY)
				worst = math.min(worst, front)
			end
			expect(`{case.name}: {worst > 0.4}`).toBe(`{case.name}: true`)
		end
	end)

	it("only touches them at the hit, not before", function()
		for _, case in FIGHTS do
			local film = filmOf(case.fight)
			expect(gapAt(film, -0.03, case.facing) > 0).toBe(true)
			expect(film.extensionAt(-glove.extendTime)).toBe(0)
		end
	end)

	it("moves them without a jump, before the hit and after it", function()
		for _, case in FIGHTS do
			local film = filmOf(case.fight)
			local throw = KnockRules.impulse(WAY, case.fight.damage or 99, Config.knockback).Magnitude
			local last = ReplayFilm.middleAt(film.victim, -0.3)
			for step = -29, 40 do
				local now = ReplayFilm.middleAt(film.victim, step / 100)
				local speed = (now - last).Magnitude * 100
				local most = if step <= 0 then RUN * 1.3 else throw * 1.6 + GRAVITY * step / 100
				expect(`{case.name} at {step}: {speed <= most}`).toBe(`{case.name} at {step}: true`)
				last = now
			end
		end
	end)

	it("shows somebody who just got out of the way when the glove did touch them", function()
		-- (The server had them 2.6 studs beside the glove when it hit them where they were a moment before.)
		local film = filmOf({ at = AHEAD + Vector3.zAxis * 2.6, run = Vector3.zAxis * RUN })
		local gap = gapAt(film, 0, Vector3.zAxis)
		expect(gap < 0.1 and gap > -0.6).toBe(true)
		expect((film.point - film.hit.point).Magnitude < 0.3).toBe(true)
	end)

	it("lands on their body, not on a hand that swings in front of it", function()
		local fight: Fight = { at = AHEAD + Vector3.zAxis * 0.9, run = -WAY * RUN, swing = 2 }
		local film = filmOf(fight)
		expect((film.point - film.hit.point):Dot(WAY) > 1).toBe(true)
		local gap = gapAt(film, 0, -WAY)
		expect(gap < 0.1 and gap > -0.6).toBe(true)
		-- (But when the glove touches nothing else, it is the hand.)
		film = filmOf({ at = AHEAD + Vector3.zAxis * 3.2, swing = 2 })
		expect((film.point - film.hit.point).Magnitude < 0.1).toBe(true)
	end)

	it("lets the glove push somebody along, and takes it back in the end", function()
		local film = filmOf({ at = Vector3.new(4.5, 20, 0), damage = 33 })
		local touched = film.extensionAt(0)
		expect(film.extensionAt(0.1) > touched + 0.5).toBe(true)
		expect(film.extensionAt(0.6)).toBe(0)
	end)

	it("also shows a punch whose glove was never seen", function()
		local film = filmOf({ at = AHEAD, run = -WAY * RUN, gloveSeen = false })
		expect((film.point - film.hit.point).Magnitude < 1e-3).toBe(true)
		expect((ReplayFilm.middleAt(film.victim, 0) - AHEAD).Magnitude < 0.01).toBe(true)
		expect(film.extensionAt(0)).toBe(0)
		expect((ReplayFilm.gloveAt(film.puncher, 0))).toBeNil()
	end)

	it("keeps a body where it went into the water", function()
		local film = filmOf({ at = AHEAD })
		local entry = ReplayFilm.middleAt(film.victim, film.plan.flight)
		local later = ReplayFilm.middleAt(film.victim, film.plan.flight + 0.3)
		expect(math.abs(entry.Y - 12) < 2.5).toBe(true)
		expect(((later - entry) * Vector3.new(1, 0, 1)).Magnitude <= 1.5).toBe(true)
		expect(later.Y < entry.Y).toBe(true)
	end)

	it("knows how low and how high somebody reaches", function()
		local film = filmOf({ at = AHEAD })
		local low, high = ReplayFilm.reachAt(film.victim, 0)
		expect(low).toBeCloseTo(AHEAD.Y - 3)
		expect(high).toBeCloseTo(AHEAD.Y + 2.2)
		local later = ReplayFilm.reachAt(film.victim, 0.1)
		expect(later > low + 1).toBe(true)
		-- (A body without parts of its own reaches as far as its middle.)
		film.puncher.track.solid = {}
		low, high = ReplayFilm.reachAt(film.puncher, 0)
		expect(low).toBeCloseTo(20)
		expect(high).toBeCloseTo(20)
	end)

	it("says what is wrong when there is no film", function()
		local hit, landing = record({ at = AHEAD })
		local _, far = ReplayFilm.make(hit, landing + WAY * 60, settings)
		expect(far).toBe("the splash was somewhere else")
		hit.landedAt = nil
		local _, dry = ReplayFilm.make(hit, landing, settings)
		expect(dry).toBe("the splash was not seen")
		local late, there = record({ at = AHEAD, run = -WAY * RUN })
		while late.victim.times[1] < HIT - 0.3 do
			table.remove(late.victim.times, 1)
			table.remove(late.victim.looks, 1)
		end
		local _, short = ReplayFilm.make(late, there, settings)
		expect(short).toBe("the player was not seen before the punch")
		table.clear(late.puncher.times)
		expect((ReplayFilm.make(late, there, settings))).toBeNil()
	end)
end)
