--!strict

-- Keeps track of the punches in flight and works out what each one hits. Plain bookkeeping on the time and positions
-- it is given, so it can be tested; PunchService feeds it from the real world.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

local Punches = {}

-- A body that can be hit, and the places it was at over the lag forgiveness window (any of them counts).
export type Body = {
	model: Model,
	positions: { Vector3 },
}

export type Hit = {
	attacker: number,
	victim: Model,
	-- Where the victim was when the glove touched them, and the way the glove was going.
	position: Vector3,
	direction: Vector3,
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
	-- nothing. Nil before their first punch.
	lockedUntil: (attacker: number) -> number?,
	-- Moves every glove on to `now` and returns what they hit since the last step.
	step: (now: number, bodies: { Body }) -> { Hit },
	-- Stops the punch `attacker` has out, if any: it hits nothing more (they were knocked down while throwing it).
	cancel: (attacker: number) -> (),
	-- Forgets a player (they left, or their character was removed).
	forget: (attacker: number) -> (),
}

function Punches.new(glove: Config.GloveSettings): Punches
	local active: { [number]: Punch } = {}
	local lastStart: { [number]: number } = {}
	-- When each attacker's last punch was due: never sooner than the one before it plus its lock time. A press may come
	-- a little early (lag), but the early bits add up here, so asking early every time does not punch faster.
	local dueStart: { [number]: number } = {}
	-- Whether each attacker's last punch hit something that counted.
	local hitLast: { [number]: boolean } = {}

	return {
		start = function(attacker: number, own: Model, now: number, held: Vector3, direction: Vector3): boolean
			local last = lastStart[attacker]
			local missed = last ~= nil and not hitLast[attacker]
			if not PunchRules.canStart(if last ~= nil then now - last else nil, missed, glove) then
				return false
			end
			local due = if last ~= nil then dueStart[attacker] + PunchRules.lockTime(missed, glove) else now
			if now < due - glove.runSlack then
				return false
			end
			lastStart[attacker] = now
			dueStart[attacker] = math.max(now, due)
			hitLast[attacker] = false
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
			return last + PunchRules.lockTime(not hitLast[attacker], glove)
		end,
		step = function(now: number, bodies: { Body }): { Hit }
			local hits: { Hit } = {}
			for attacker, punch in active do
				local elapsed = now - punch.startedAt
				local reached = PunchRules.extension(math.min(elapsed, glove.extendTime - 1e-6), glove)
				if elapsed >= glove.extendTime then
					reached = glove.reach
				end
				for _, body in bodies do
					if body.model == punch.own or punch.hit[body.model] then
						continue
					end
					for _, position in body.positions do
						if PunchRules.hits(punch.held, punch.direction, punch.reached, reached, position, glove) then
							punch.hit[body.model] = true
							table.insert(hits, {
								attacker = attacker,
								victim = body.model,
								position = position,
								direction = punch.direction,
							})
							break
						end
					end
				end
				punch.reached = reached
				-- The glove only hits on its way out; after that, the punch has nothing more to check.
				if elapsed >= glove.extendTime then
					active[attacker] = nil
				end
			end
			return hits
		end,
		cancel = function(attacker: number)
			active[attacker] = nil
		end,
		forget = function(attacker: number)
			active[attacker] = nil
			lastStart[attacker] = nil
			dueStart[attacker] = nil
			hitLast[attacker] = nil
		end,
	}
end

return Punches
