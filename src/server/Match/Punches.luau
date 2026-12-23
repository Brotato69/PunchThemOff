--!strict

-- Keeps track of the punches in flight and works out what each one hits. Plain bookkeeping on the time and positions
-- it is given, so it can be tested; PunchService feeds it from the real world.
--
-- A glove on its way out hits the bodies it reaches. When it touches another glove on its way out first, both punches
-- end in a clash (see the design note of 22 Dec 2026): nobody is hit, both gloves spring back and can hit nothing more,
-- and every player whose glove was in it hops back (PunchService and ClashHops see to that). Whatever a glove touches
-- first decides: within one step of the server, a body counts first.
--
-- Avatars are hit where their real body parts are (AdaptiveHitboxes); Punch Park's targets are round bodies of a fixed
-- size (PunchRules.hits).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

local Punches = {}

-- An avatar that can be hit (a player, a test fighter or the training dummy), with its body parts as they were over the
-- lag forgiveness window, newest first (any of those moments counts). One without body parts cannot be hit.
export type Avatar = {
	kind: "Avatar",
	model: Model,
	snapshots: { AdaptiveHitboxes.Snapshot },
}

-- Something that is no avatar but can be punched (a Punch Park target), and the places its middle was at over the lag
-- forgiveness window (any of them counts).
export type Target = {
	kind: "Target",
	model: Model,
	positions: { Vector3 },
}

export type Body = Avatar | Target

export type Hit = {
	attacker: number,
	victim: Model,
	-- Where the glove touched the victim, and the way the glove was going.
	position: Vector3,
	direction: Vector3,
}

-- Two or more gloves on their way out touched. Every glove that touched one of them is in it too.
export type Clash = {
	-- Everyone whose glove was in it (their ids, smallest first), and each one's body.
	attackers: { number },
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
	attacker: number,
	-- The attacker's own body, which their glove never hits.
	own: Model,
	startedAt: number,
	held: Vector3,
	direction: Vector3,
	-- How far out the glove had got at the last step.
	reached: number,
	hit: { [Model]: boolean },
}

export type Punches = {
	-- Starts a punch for `attacker` if their last one is over (a moment later when it missed). Returns whether it
	-- started.
	start: (attacker: number, own: Model, now: number, held: Vector3, direction: Vector3) -> boolean,
	-- A hit by `attacker`'s current punch counted, so it is no miss.
	landed: (attacker: number) -> (),
	-- Whether `attacker` has a punch out right now.
	isPunching: (attacker: number, now: number) -> boolean,
	-- Until when `attacker`'s latest punch keeps them in place: out and back, and a moment longer while it has hit
	-- nothing; or, when it ended in a clash, until their glove is back and they have landed from the hop. Nil before
	-- their first punch.
	lockedUntil: (attacker: number) -> number?,
	-- Moves every glove on to `now` and returns what they hit since the last step, and the gloves that clashed.
	step: (now: number, bodies: { Body }) -> ({ Hit }, { Clash }),
	-- Stops the punch `attacker` has out, if any: it hits nothing more (they were knocked down while throwing it).
	cancel: (attacker: number) -> (),
	-- Forgets a player (they left, or their character was removed).
	forget: (attacker: number) -> (),
}

-- Where a glove on its way out is now, and where it was `lagForgiveness` seconds ago (or where it started, if later).
type GloveSpot = { now: Vector3, from: Vector3 }

type Touch = { a: number, b: number, distance: number }

-- Where a glove, moving from `from` to `to` studs out on this punch, first touches `body`. Nil if it does not.
local function contactOf(punch: Punch, from: number, to: number, body: Body, glove: Config.GloveSettings): Vector3?
	if body.kind == "Avatar" then
		return AdaptiveHitboxes.firstContact(
			PunchRules.glovePosition(punch.held, punch.direction, from),
			PunchRules.glovePosition(punch.held, punch.direction, to),
			body.snapshots,
			glove.hitRadius + glove.bodyContactTolerance
		)
	end
	for _, position in body.positions do
		if PunchRules.hits(punch.held, punch.direction, from, to, position, glove) then
			-- The side of the target that faced the puncher.
			return position - punch.direction * glove.bodyRadius
		end
	end
	return nil
end

function Punches.new(glove: Config.GloveSettings, options: Options?): Punches
	local mayClash = if options ~= nil then options.mayClash else nil
	local mayHit = if options ~= nil then options.mayHit else nil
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

	-- Which of these gloves touched: every glove against every other, except those that hit a body this step (a body
	-- counts first) and those whose owner was hit this step (they go down, and their punch ends).
	local function findTouches(
		spots: { [number]: GloveSpot },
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
				if mayClash ~= nil and not mayClash(a, b) then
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
	-- hop has landed.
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
			local bodies: { [number]: Model } = {}
			local inIt: { [number]: boolean } = {}
			for _, attacker in attackers do
				middle += spots[attacker].now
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
				bodies = bodies,
				point = middle / #attackers,
				partners = partners,
			})
		end
		return clashes
	end

	return {
		start = function(attacker: number, own: Model, now: number, held: Vector3, direction: Vector3): boolean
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
				attacker = attacker,
				own = own,
				startedAt = now,
				held = held,
				direction = direction,
				reached = 0,
				hit = {},
			}
			return true
		end,
		landed = function(attacker: number)
			if lastStart[attacker] ~= nil then
				hitLast[attacker] = true
			end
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
			-- Where each glove is now, which gloves hit a body this step, and whose bodies were hit.
			local spots: { [number]: GloveSpot } = {}
			local hitBody: { [number]: boolean } = {}
			local struck: { [Model]: boolean } = {}
			local over: { number } = {}
			for attacker, punch in active do
				local elapsed = now - punch.startedAt
				local reached = PunchRules.outward(elapsed, glove)
				for _, body in bodies do
					if body.model == punch.own or punch.hit[body.model] then
						continue
					end
					if mayHit ~= nil and not mayHit(attacker, body.model) then
						continue
					end
					local contact = contactOf(punch, punch.reached, reached, body, glove)
					if contact == nil then
						continue
					end
					punch.hit[body.model] = true
					hitBody[attacker] = true
					struck[body.model] = true
					table.insert(hits, {
						attacker = attacker,
						victim = body.model,
						position = contact,
						direction = punch.direction,
					})
				end
				punch.reached = reached
				spots[attacker] = {
					now = PunchRules.glovePosition(punch.held, punch.direction, reached),
					from = PunchRules.glovePosition(
						punch.held,
						punch.direction,
						PunchRules.outward(elapsed - glove.lagForgiveness, glove)
					),
				}
				-- The glove only hits on its way out; after that, the punch has nothing more to check.
				if elapsed >= glove.extendTime then
					table.insert(over, attacker)
				end
			end
			local clashes = clash(now, spots, findTouches(spots, hitBody, struck))
			for _, attacker in over do
				active[attacker] = nil
			end
			return hits, clashes
		end,
		cancel = function(attacker: number)
			active[attacker] = nil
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
