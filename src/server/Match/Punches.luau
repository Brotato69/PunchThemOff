--!strict

-- Keeps track of the punches in flight and works out what each one hits. Plain bookkeeping on the time and positions
-- it is given, so it can be tested; PunchService feeds it from the real world.
--
-- A glove on its way out hits the bodies it reaches. When it touches another glove on its way out first, both punches
-- end in a clash (see the design note of 22 Dec 2026): nobody is hit, both gloves spring back and can hit nothing more,
-- and every player whose glove was in it hops back (PunchService and ClashHops see to that). Whatever a glove touches
-- first decides: within one slice of time (a step of the server, or part of a long one), a body counts first.
--
-- Where a glove goes out from, and which way, is PunchAim's: a punch touches nothing until it is aimed. Someone who
-- punches while running or turning is seen in the wrong place at first. Once the server has seen where they really
-- stood, their glove is aimed again: its whole way out is followed anew, slice by slice, against where everyone was at
-- the time. As long as it is not certain which way a glove went, it only hits a body that it touches either way.
--
-- Avatars are hit where their real body parts are (AdaptiveHitboxes); the pops of Punch-a-Pop are round bodies of a
-- fixed size (PunchRules.hits).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

local Punches = {}

-- An avatar that can be hit (a player, a test fighter or a lobby dummy). `during` gives its body parts from one moment
-- to another, newest first (any of those moments counts). One without body parts cannot be hit.
export type Avatar = {
	kind: "Avatar",
	model: Model,
	during: (from: number, to: number) -> { AdaptiveHitboxes.Snapshot },
}

-- Something that is no avatar but can be punched (a pop of Punch-a-Pop). `during` gives the places its middle was at
-- from one moment to another (any of them counts).
export type Target = {
	kind: "Target",
	model: Model,
	during: (from: number, to: number) -> { Vector3 },
}

export type Body = Avatar | Target

-- How a punch goes out: which way, and where the glove is held this many seconds after the punch started (it goes along
-- with the body that holds it).
export type Aim = {
	direction: Vector3,
	heldAt: (elapsed: number) -> Vector3,
	-- The furthest ways to either side it may have gone just as well, while nobody can tell. Nil: it went this way.
	others: { Aim }?,
}

export type Hit = {
	attacker: number,
	-- The number the attacker's screen gave this punch.
	press: number,
	victim: Model,
	-- Where the glove touched the victim, and the way the glove was going.
	position: Vector3,
	direction: Vector3,
}

-- Two or more gloves on their way out touched. Every glove that touched one of them is in it too.
export type Clash = {
	-- Everyone whose glove was in it (their ids, smallest first), the number each one's screen gave their punch (in the
	-- same order), and each one's body.
	attackers: { number },
	presses: { number },
	bodies: { [number]: Model },
	-- Where the gloves met: the middle of all of them.
	point: Vector3,
	-- For each of them, the one whose glove touched theirs (the nearest, if several did). That one gets the credit if
	-- this player falls in the water soon after.
	partners: { [number]: number },
}

export type Options = {
	-- Whether the gloves of these two may clash (both are fighting). Nil: any two may.
	mayClash: ((a: number, b: number) -> boolean)?,
	-- Whether `attacker` may hit this body right now. A body they may not hit is not in the glove's way at all: it
	-- neither takes the hit nor keeps the glove from clashing. Nil: anyone may hit any body.
	mayHit: ((attacker: number, victim: Model) -> boolean)?,
}

type Punch = {
	-- The attacker's own body, which their glove never hits.
	own: Model,
	-- The number the attacker's screen gave this punch, to tell it apart from their other ones.
	press: number,
	startedAt: number,
	-- How the glove goes out. Nil until that is known: it touches nothing before.
	aim: Aim?,
	-- Up to what time the glove has been followed on its way out.
	followedTo: number,
	-- Where the glove touched each body in each of the ways it may have gone (see Aim.others; the first is the aim itself).
	touched: { [Model]: { [number]: Vector3 } },
	hit: { [Model]: boolean },
}

export type Punches = {
	-- Starts a punch for `attacker` if their last one is over (a moment later when it missed). Returns whether it
	-- started. Its glove touches nothing until it is aimed. `press`: the number their screen gave it (nil: 0, for a test
	-- fighter).
	start: (attacker: number, own: Model, now: number, press: number?) -> boolean,
	-- `attacker`'s glove goes out this way, from the start of their punch. If it was aimed before, they turn out to have
	-- punched from another place or another way: the next step follows the whole way out anew, against where everyone was
	-- at the time. Nobody is hit twice by one punch, and what it hit before stays hit.
	aim: (attacker: number, aim: Aim) -> (),
	-- A hit by `attacker`'s current punch counted, so it is no miss.
	landed: (attacker: number) -> (),
	-- Whether `attacker`'s current punch has touched anybody yet.
	hasHit: (attacker: number) -> boolean,
	-- Whether `attacker` has a punch out right now.
	isPunching: (attacker: number, now: number) -> boolean,
	-- Until when `attacker`'s latest punch keeps them in place: out and back, and a moment longer while it has hit
	-- nothing; or, when it ended in a clash, until their glove is back and they have landed from the hop. Nil before
	-- their first punch.
	lockedUntil: (attacker: number) -> number?,
	-- Moves every glove on to `now` and returns what they hit since the last step, and the gloves that clashed.
	step: (now: number, bodies: { Body }) -> ({ Hit }, { Clash }),
	-- Stops the punch `attacker` has out, if any: it hits nothing more (they were knocked down while throwing it, or the
	-- referee put them back). Returns the number of the punch that was stopped.
	cancel: (attacker: number) -> number?,
	-- Forgets a player (they left).
	forget: (attacker: number) -> (),
}

-- Where a glove on its way out is now, and where it was `lagForgiveness` seconds ago (or where it started, if later).
type GloveSpot = { now: Vector3, from: Vector3 }

type Touch = { a: number, b: number, distance: number }

-- Gloves are followed in slices of at most this long, in seconds, so what a glove touches first counts even when the
-- server takes a long step or follows a glove's whole way out at once.
local SLICE_SECONDS = 1 / 30

-- Where a glove aimed like this is, `elapsed` seconds after the punch started. It stays all the way out once it is there:
-- only its way out counts.
local function gloveAt(aim: Aim, elapsed: number, glove: Config.GloveSettings): Vector3
	local out = math.clamp(elapsed, 0, glove.extendTime)
	return PunchRules.glovePosition(aim.heldAt(out), aim.direction, PunchRules.outward(out, glove))
end

-- Where a glove, moving from `from` to `to`, first touches a body that could be hit where it was from time `since` to
-- `now`. Nil if it does not.
local function contactOf(
	from: Vector3,
	to: Vector3,
	direction: Vector3,
	body: Body,
	since: number,
	now: number,
	glove: Config.GloveSettings
): Vector3?
	if body.kind == "Avatar" then
		local radius = glove.hitRadius + glove.bodyContactTolerance
		return AdaptiveHitboxes.firstContact(from, to, body.during(since, now), radius)
	end
	for _, position in body.during(since, now) do
		if PunchRules.hits(from, to, position, glove) then
			-- The side of the target that faced the puncher.
			return position - direction * glove.bodyRadius
		end
	end
	return nil
end

-- Where the glove of a punch aimed like this touches a body on its way from where it was followed to, up to `to`. While
-- it may have gone other ways just as well, that is nothing until it has touched the body in all of them.
local function touchOf(punch: Punch, aim: Aim, body: Body, to: number, glove: Config.GloveSettings): Vector3?
	local function contact(way: Aim): Vector3?
		local reached = gloveAt(way, punch.followedTo - punch.startedAt, glove)
		local reaches = gloveAt(way, to - punch.startedAt, glove)
		return contactOf(reached, reaches, way.direction, body, to - glove.lagForgiveness, to, glove)
	end
	local others = aim.others
	if others == nil then
		return contact(aim)
	end
	local touched = punch.touched[body.model] or {}
	punch.touched[body.model] = touched
	touched[1] = touched[1] or contact(aim)
	local inAll = touched[1] ~= nil
	for index, way in others do
		touched[index + 1] = touched[index + 1] or contact(way)
		inAll = inAll and touched[index + 1] ~= nil
	end
	return if inAll then touched[1] else nil
end

function Punches.new(glove: Config.GloveSettings, options: Options?): Punches
	local mayClash = if options ~= nil then options.mayClash else nil
	local mayHit = if options ~= nil then options.mayHit else nil
	-- Every punch whose glove is on its way out, or was a moment ago: another glove that is aimed again may turn out to
	-- have met it.
	local active: { [number]: Punch } = {}
	local lastStart: { [number]: number } = {}
	-- When each attacker's last punch was due: never sooner than the one before it plus its lock time. A press may come
	-- a little early (lag), but the early bits add up here, so asking early every time does not punch faster.
	local dueStart: { [number]: number } = {}
	-- Whether each attacker's last punch hit something that counted.
	local hitLast: { [number]: boolean } = {}
	-- How long each attacker's last punch keeps them locked (from its start), when it ended in a clash.
	local clashLock: { [number]: number } = {}

	-- How long the last punch of `attacker` keeps them locked, from its start: out and back (a moment longer when it hit
	-- nothing), or until their glove is back and they have landed when it ended in a clash.
	local function lockOf(attacker: number): number
		local clashed = clashLock[attacker]
		if clashed ~= nil then
			return clashed
		end
		return PunchRules.lockTime(not hitLast[attacker], glove)
	end

	-- Which of these gloves touched: every glove against every other, except those that hit a body in this slice (a body
	-- counts first), those whose owner was hit in it (they go down, and their punch ends), and two that were both
	-- followed through this slice before.
	local function findTouches(
		spots: { [number]: GloveSpot },
		followed: { [number]: boolean },
		hitBody: { [number]: boolean },
		struck: { [Model]: boolean }
	): { Touch }
		local attackers: { number } = {}
		for attacker in spots do
			local punch = active[attacker]
			if not hitBody[attacker] and not struck[punch.own] then
				table.insert(attackers, attacker)
			end
		end
		table.sort(attackers)
		local touches: { Touch } = {}
		for first = 1, #attackers do
			local a = attackers[first]
			for second = first + 1, #attackers do
				local b = attackers[second]
				if not (followed[a] or followed[b]) or (mayClash ~= nil and not mayClash(a, b)) then
					continue
				end
				local touching, distance =
					PunchRules.glovesTouch(spots[a].now, spots[a].from, spots[b].now, spots[b].from, glove)
				if touching then
					table.insert(touches, { a = a, b = b, distance = distance })
				end
			end
		end
		return touches
	end

	-- Groups the gloves that touched into clashes (a glove that touched two others brings both into its clash), and ends
	-- those punches: they hit nothing more, count as no miss, and keep the player locked until the glove is back and the
	-- hop has landed (both start `now`).
	local function clash(now: number, spots: { [number]: GloveSpot }, touches: { Touch }): { Clash }
		local leader: { [number]: number } = {}
		local function find(attacker: number): number
			local current = attacker
			while leader[current] ~= nil and leader[current] ~= current do
				current = leader[current]
			end
			return current
		end
		for _, touch in touches do
			leader[touch.a] = leader[touch.a] or touch.a
			leader[touch.b] = leader[touch.b] or touch.b
			local a, b = find(touch.a), find(touch.b)
			if a ~= b then
				leader[math.max(a, b)] = math.min(a, b)
			end
		end

		local groups: { [number]: { number } } = {}
		local order: { number } = {}
		for attacker in leader do
			local group = find(attacker)
			if groups[group] == nil then
				groups[group] = {}
				table.insert(order, group)
			end
			table.insert(groups[group], attacker)
		end
		table.sort(order)

		local clashes: { Clash } = {}
		for _, group in order do
			local attackers = groups[group]
			table.sort(attackers)
			local middle = Vector3.zero
			local presses: { number } = {}
			local bodies: { [number]: Model } = {}
			local inIt: { [number]: boolean } = {}
			for _, attacker in attackers do
				middle += spots[attacker].now
				table.insert(presses, active[attacker].press)
				bodies[attacker] = active[attacker].own
				inIt[attacker] = true
			end
			-- The nearest glove that touched each one's glove (the first of them, when two came as near).
			local partners: { [number]: number } = {}
			local nearest: { [number]: number } = {}
			for _, touch in touches do
				for _, pair in { { touch.a, touch.b }, { touch.b, touch.a } } do
					local attacker, other = pair[1], pair[2]
					if inIt[attacker] and (nearest[attacker] == nil or touch.distance < nearest[attacker]) then
						nearest[attacker] = touch.distance
						partners[attacker] = other
					end
				end
			end
			for _, attacker in attackers do
				local started = lastStart[attacker] or now
				clashLock[attacker] = PunchRules.clashLockTime(now - started, glove)
				hitLast[attacker] = true
				active[attacker] = nil
			end
			table.insert(clashes, {
				attackers = attackers,
				presses = presses,
				bodies = bodies,
				point = middle / #attackers,
				partners = partners,
			})
		end
		return clashes
	end

	-- Follows every glove that is on its way out through one slice of time, from `from` to `to`, and adds what they hit
	-- and which of them clashed. `order`: who has a punch, in the order they are looked at. `down`: the bodies that were
	-- hit in an earlier slice of this step, whose own punches have stopped.
	local function follow(
		order: { number },
		from: number,
		to: number,
		now: number,
		bodies: { Body },
		down: { [Model]: boolean },
		hits: { Hit },
		clashes: { Clash }
	)
		-- Where each glove is at the end of the slice, which ones were followed through it only now, which of them hit a
		-- body in it, and whose bodies were hit.
		local spots: { [number]: GloveSpot } = {}
		local followed: { [number]: boolean } = {}
		local hitBody: { [number]: boolean } = {}
		local struck: { [Model]: boolean } = {}
		for _, attacker in order do
			local punch: Punch? = active[attacker]
			local aim = if punch ~= nil then punch.aim else nil
			if punch == nil or aim == nil or down[punch.own] then
				continue
			end
			-- A glove only touches anything on its way out.
			if punch.startedAt >= to or from - punch.startedAt >= glove.extendTime then
				continue
			end
			local elapsed = to - punch.startedAt
			local reaches = gloveAt(aim, elapsed, glove)
			spots[attacker] = { now = reaches, from = gloveAt(aim, elapsed - glove.lagForgiveness, glove) }
			if punch.followedTo >= to then
				continue
			end
			followed[attacker] = true
			for _, body in bodies do
				if body.model == punch.own or punch.hit[body.model] then
					continue
				end
				if mayHit ~= nil and not mayHit(attacker, body.model) then
					continue
				end
				local contact = touchOf(punch, aim, body, to, glove)
				if contact == nil then
					continue
				end
				punch.hit[body.model] = true
				hitBody[attacker] = true
				struck[body.model] = true
				table.insert(hits, {
					attacker = attacker,
					press = punch.press,
					victim = body.model,
					position = contact,
					direction = aim.direction,
				})
			end
			punch.followedTo = to
		end
		for _, found in clash(now, spots, findTouches(spots, followed, hitBody, struck)) do
			table.insert(clashes, found)
		end
		for body in struck do
			down[body] = true
		end
	end

	return {
		start = function(attacker: number, own: Model, now: number, press: number?): boolean
			local last = lastStart[attacker]
			local lock = if last ~= nil then lockOf(attacker) else 0
			if not PunchRules.mayStartAfter(if last ~= nil then now - last else nil, lock, glove) then
				return false
			end
			local due = if last ~= nil then dueStart[attacker] + lock else now
			if now < due - glove.runSlack then
				return false
			end
			lastStart[attacker] = now
			dueStart[attacker] = math.max(now, due)
			hitLast[attacker] = false
			clashLock[attacker] = nil
			active[attacker] = {
				own = own,
				press = press or 0,
				startedAt = now,
				aim = nil,
				followedTo = now,
				touched = {},
				hit = {},
			}
			return true
		end,
		aim = function(attacker: number, aim: Aim)
			local punch: Punch? = active[attacker]
			if punch ~= nil then
				punch.aim = aim
				punch.followedTo = punch.startedAt
				punch.touched = {}
			end
		end,
		landed = function(attacker: number)
			if lastStart[attacker] ~= nil then
				hitLast[attacker] = true
			end
		end,
		hasHit = function(attacker: number): boolean
			local punch: Punch? = active[attacker]
			return punch ~= nil and next(punch.hit) ~= nil
		end,
		isPunching = function(attacker: number, now: number): boolean
			local last = lastStart[attacker]
			return last ~= nil and now - last < PunchRules.duration(glove)
		end,
		lockedUntil = function(attacker: number): number?
			local last = lastStart[attacker]
			if last == nil then
				return nil
			end
			return last + lockOf(attacker)
		end,
		step = function(now: number, bodies: { Body }): ({ Hit }, { Clash })
			local hits: { Hit } = {}
			local clashes: { Clash } = {}
			-- From the first moment some glove still has to be followed from, to the moment the last one is all the way out.
			local order: { number } = {}
			local from, last = now, -math.huge
			for attacker, punch in active do
				table.insert(order, attacker)
				local outAt = punch.startedAt + glove.extendTime
				if punch.aim ~= nil and punch.followedTo < outAt then
					from = math.min(from, punch.followedTo)
					last = math.max(last, outAt)
				end
			end
			table.sort(order)
			local down: { [Model]: boolean } = {}
			while from < math.min(now, last) do
				local to = math.min(from + SLICE_SECONDS, now)
				follow(order, from, to, now, bodies, down, hits, clashes)
				from = to
			end
			-- After this, a punch cannot be aimed again, and no glove can still turn out to have met it.
			for attacker, punch in active do
				if now - punch.startedAt >= math.max(glove.extendTime, glove.settleSeconds) then
					active[attacker] = nil
				end
			end
			return hits, clashes
		end,
		cancel = function(attacker: number): number?
			local punch: Punch? = active[attacker]
			active[attacker] = nil
			return if punch ~= nil then punch.press else nil
		end,
		forget = function(attacker: number)
			active[attacker] = nil
			lastStart[attacker] = nil
			dueStart[attacker] = nil
			hitLast[attacker] = nil
			clashLock[attacker] = nil
		end,
	}
end

return Punches
