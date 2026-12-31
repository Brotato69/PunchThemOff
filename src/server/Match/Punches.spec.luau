--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Punches = require(script.Parent.Punches)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local GLOVE: Config.GloveSettings = {
	reach = 8,
	extendTime = 0.25,
	retractTime = 0.25,
	lagForgiveness = 0.1,
	settleSeconds = 0.35,
	settleStuds = 5.5,
	drawnLateSeconds = 0.2,
	startSlack = 0.1,
	runSlack = 0.5,
	missRecovery = 0.2,
	heldDistance = 2,
	heldHeight = 0.5,
	standardChestDepth = 1,
	heldChestShare = 0.25,
	heldMostHeight = 4.3,
	hitRadius = 1,
	bodyContactTolerance = 0.15,
	bodyRadius = 1.5,
	bodyBelow = 3,
	bodyAbove = 2.5,
	standardMiddle = 3,
	clashHopDistance = 2.5,
	clashHopHeight = 1.5,
	clashHopSeconds = 0.35,
	pressLimit = { burst = 5, perSecond = 5 },
}

local FORWARD = Vector3.new(0, 0, -1)
local HELD = Vector3.new(0, 0.5, -2)

-- A round body of the old standard size (like a pop of Punch-a-Pop), which keeps these tests about time and order
-- simple. It was at any of these places whenever it is asked about.
local function body(model: Model, ...: Vector3): Punches.Body
	local places = { ... }
	return {
		kind = "Target",
		model = model,
		during = function(_from: number, _to: number): { Vector3 }
			return places
		end,
	}
end

-- A round body that moves: `placeAt` says where it is at each moment.
local function movingBody(model: Model, placeAt: (time: number) -> Vector3): Punches.Body
	return {
		kind = "Target",
		model = model,
		during = function(from: number, to: number): { Vector3 }
			return { placeAt(to), placeAt((from + to) / 2), placeAt(from) }
		end,
	}
end

-- One body part of `size` studs with its middle at `at`.
local function part(at: Vector3, size: Vector3): AdaptiveHitboxes.Box
	return { frame = CFrame.new(at), size = size }
end

-- An avatar with these body parts now, and (oldest last) a moment ago.
local function avatar(model: Model, ...: { AdaptiveHitboxes.Box }): Punches.Body
	local snapshots: { AdaptiveHitboxes.Snapshot } = {}
	for _, boxes in { ... } do
		table.insert(snapshots, AdaptiveHitboxes.snapshot(boxes))
	end
	return {
		kind = "Avatar",
		model = model,
		during = function(_from: number, _to: number): { AdaptiveHitboxes.Snapshot }
			return snapshots
		end,
	}
end

-- How the glove of a body that stands still goes out: held at `held`, along `direction`.
local function straight(held: Vector3, direction: Vector3): Punches.Aim
	return {
		direction = direction,
		heldAt = function(_elapsed: number): Vector3
			return held
		end,
	}
end

-- A punch by somebody who stands still: its glove goes out at once. Returns whether it started.
local function throw(
	punches: Punches.Punches,
	attacker: number,
	own: Model,
	now: number,
	held: Vector3,
	direction: Vector3,
	press: number?
): boolean
	local started = punches.start(attacker, own, now, press)
	if started then
		punches.aim(attacker, straight(held, direction))
	end
	return started
end

-- Where a body standing at `root` and facing `direction` holds its glove.
local function heldAt(root: Vector3, direction: Vector3): Vector3
	return root + direction * GLOVE.heldDistance + Vector3.new(0, GLOVE.heldHeight, 0)
end

describe("Punches", function()
	it("hits a body in front once the glove reaches it", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		expect(throw(punches, 1, me, 0, HELD, FORWARD)).toBe(true)
		local bodies = { body(target, Vector3.new(0, 0, -11)) }
		-- Early on the glove is still short of it.
		expect(#punches.step(0.02, bodies)).toBe(0)
		local hits = punches.step(0.25, bodies)
		expect(#hits).toBe(1)
		expect(hits[1].attacker).toBe(1)
		expect(hits[1].victim).toBe(target)
		expect(hits[1].direction).toEqual(FORWARD)
	end)

	it("hits each body at most once per punch", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		local bodies = { body(target, Vector3.new(0, 0, -5)) }
		expect(#punches.step(0.1, bodies)).toBe(1)
		expect(#punches.step(0.2, bodies)).toBe(0)
	end)

	it("never hits the puncher", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		expect(#punches.step(0.25, { body(me, Vector3.new(0, 0, -5)) })).toBe(0)
	end)

	it("does not hit on the way back", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		expect(#punches.step(0.3, {})).toBe(0)
		-- Someone stepping in front while the glove springs back is not hit.
		expect(#punches.step(0.4, { body(target, Vector3.new(0, 0, -5)) })).toBe(0)
	end)

	it("counts a hit where the body was a moment ago (lag forgiveness)", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		-- Now the body is off to the side, but a moment ago it was right in front.
		local hits = punches.step(0.25, { body(target, Vector3.new(0, 0, -6), Vector3.new(6, 0, -6)) })
		expect(#hits).toBe(1)
	end)

	it("refuses a new punch until the glove is back", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		expect(throw(punches, 1, me, 0, HELD, FORWARD)).toBe(true)
		punches.landed(1)
		expect(punches.isPunching(1, 0.3)).toBe(true)
		expect(throw(punches, 1, me, 0.3, HELD, FORWARD)).toBe(false)
		expect(throw(punches, 1, me, 0.45, HELD, FORWARD)).toBe(true)
		expect(punches.isPunching(1, 1)).toBe(false)
	end)

	it("says how long a punch keeps the player in place: longer while it has hit nothing", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		expect(punches.lockedUntil(1)).toBeNil()
		throw(punches, 1, me, 10, HELD, FORWARD)
		expect(punches.lockedUntil(1)).toBeCloseTo(10.7)
		punches.landed(1)
		expect(punches.lockedUntil(1)).toBeCloseTo(10.5)
	end)

	it("keeps a player whose punch missed waiting a moment longer", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		expect(throw(punches, 1, me, 0, HELD, FORWARD)).toBe(true)
		expect(#punches.step(0.3, {})).toBe(0)
		expect(throw(punches, 1, me, 0.45, HELD, FORWARD)).toBe(false)
		expect(throw(punches, 1, me, 0.6, HELD, FORWARD)).toBe(true)
	end)

	it("lets a player whose punch hit punch again as soon as the glove is back", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		local hits = punches.step(0.25, { body(target, Vector3.new(0, 0, -6)) })
		expect(#hits).toBe(1)
		punches.landed(1)
		expect(throw(punches, 1, me, 0.4, HELD, FORWARD)).toBe(true)
	end)

	it("judges every punch on its own: a hit before does not excuse a miss now", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		punches.landed(1)
		expect(throw(punches, 1, me, 0.5, HELD, FORWARD)).toBe(true)
		expect(throw(punches, 1, me, 0.95, HELD, FORWARD)).toBe(false)
		expect(throw(punches, 1, me, 1.1, HELD, FORWARD)).toBe(true)
	end)

	it("lets nobody punch faster than one punch per glove cycle by asking early every time", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		-- A cheater asks to punch a hundred times a second for 10 seconds, and every punch hits.
		local started = 0
		for step = 0, 1000 do
			if throw(punches, 1, me, step / 100, HELD, FORWARD) then
				started += 1
				punches.landed(1)
			end
		end
		-- Pressing right as the glove is back gets 21 punches in these 10 seconds (one every 0.5 s). Asking early every
		-- time, which a single early press is allowed (lag), would get 26; it gains one at most.
		expect(started >= 20).toBe(true)
		expect(started <= 22).toBe(true)
	end)

	it("does not refuse a player whose lag shrinks over a run of punches", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		-- Every press arrives 0.03 s sooner than it is due, because the player's lag shrinks a little each time.
		local now = 0
		for _ = 1, 12 do
			expect(throw(punches, 1, me, now, HELD, FORWARD)).toBe(true)
			punches.landed(1)
			now += 0.5 - 0.03
		end
	end)

	it("is due again at once after a pause", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		-- Five early presses in a row (0.09 s early each) use up the early time a run of punches may have...
		local now = 0
		for _ = 1, 6 do
			expect(throw(punches, 1, me, now, HELD, FORWARD)).toBe(true)
			punches.landed(1)
			now += 0.41
		end
		expect(throw(punches, 1, me, now, HELD, FORWARD)).toBe(false)
		-- ...but after a short pause the player may press early again.
		expect(throw(punches, 1, me, now + 1, HELD, FORWARD)).toBe(true)
		punches.landed(1)
		expect(throw(punches, 1, me, now + 1.41, HELD, FORWARD)).toBe(true)
	end)

	it("hits nothing more with a punch that was stopped", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		punches.cancel(1)
		expect(#punches.step(0.2, { body(target, Vector3.new(0, 0, -5)) })).toBe(0)
		-- The glove still has to come back before the next punch.
		expect(throw(punches, 1, me, 0.2, HELD, FORWARD)).toBe(false)
	end)

	it("lets a forgotten player punch again at once", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		punches.forget(1)
		expect(throw(punches, 1, me, 0.1, HELD, FORWARD)).toBe(true)
	end)
end)

describe("Punches: real body shapes", function()
	local BODY = Vector3.new(2, 2, 1)

	it("hits an avatar where its body parts are, and reports where the glove touched", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		-- A chest 1 stud deep with its middle 6 studs away: the glove touches its front.
		local hits = punches.step(0.25, { avatar(target, { part(Vector3.new(0, 0, -6), BODY) }) })
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(target)
		expect(hits[1].position.Z).toBeCloseTo(-5.5, 3)
	end)

	it("reaches as far as the glove itself, and no further", function()
		-- All the way out, the glove's middle is 10 studs away. It is 1 stud thick, and 0.15 studs short still counts.
		for _, case in { { front = 11.1, hit = true }, { front = 11.2, hit = false } } do
			local punches = Punches.new(GLOVE)
			local me, target = Instance.new("Model"), Instance.new("Model")
			throw(punches, 1, me, 0, HELD, FORWARD)
			local middle = Vector3.new(0, 0.5, -case.front - BODY.Z / 2)
			expect(#punches.step(0.25, { avatar(target, { part(middle, BODY) }) })).toBe(if case.hit then 1 else 0)
		end
	end)

	it("passes over a small avatar, and hits a tall one standing in the same place", function()
		local punches = Punches.new(GLOVE)
		local me, small, tall = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		-- Both stand on the floor 3 studs below: the small one is 2 studs tall, the tall one 5.
		local hits = punches.step(0.25, {
			avatar(small, { part(Vector3.new(0, -2, -6), Vector3.new(1, 2, 1)) }),
			avatar(tall, { part(Vector3.new(0, -0.5, -6), Vector3.new(2, 5, 1)) }),
		})
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(tall)
	end)

	it("counts one hit, however many body parts the glove touches", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		local bodies = {
			avatar(target, {
				part(Vector3.new(0, 0, -6), BODY),
				part(Vector3.new(0, 1.5, -6), Vector3.one),
				part(Vector3.new(0.5, 0, -5), Vector3.one),
			}),
		}
		expect(#punches.step(0.15, bodies)).toBe(1)
		expect(#punches.step(0.25, bodies)).toBe(0)
	end)

	it("counts an avatar where it was a moment ago (lag forgiveness)", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		local now, before = part(Vector3.new(8, 0, -6), BODY), part(Vector3.new(0, 0, -6), BODY)
		expect(#punches.step(0.25, { avatar(target, { now }, { before }) })).toBe(1)
	end)

	it("cannot hit an avatar with no body parts: there is no invisible standard body", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		expect(#punches.step(0.25, { avatar(target) })).toBe(0)
	end)
end)

describe("Punches: who may be hit", function()
	it("passes a body the puncher may not hit, and hits it once they may", function()
		local allowed = false
		local punches = Punches.new(GLOVE, {
			mayHit = function(_attacker: number, _victim: Model): boolean
				return allowed
			end,
		})
		local me, target = Instance.new("Model"), Instance.new("Model")
		local bodies = { body(target, Vector3.new(0, 0, -8)) }
		throw(punches, 1, me, 0, HELD, FORWARD)
		expect(#punches.step(0.15, bodies)).toBe(0)
		allowed = true
		expect(#punches.step(0.2, bodies)).toBe(1)
	end)

	it("still clashes two gloves when one of them reaches a body it may not hit", function()
		local bystander = Instance.new("Model")
		local one, two = Instance.new("Model"), Instance.new("Model")
		local other = Vector3.new(0, 0, -9)
		-- Someone who is not in the fight stands right where the gloves meet.
		local bodies = { body(bystander, Vector3.new(0, 0, -4.5)), body(one, Vector3.zero), body(two, other) }
		local function clashesWith(mayHit: ((number, Model) -> boolean)?): (number, number)
			local punches = Punches.new(GLOVE, { mayHit = mayHit })
			throw(punches, 1, one, 0, heldAt(Vector3.zero, FORWARD), FORWARD)
			throw(punches, 2, two, 0, heldAt(other, -FORWARD), -FORWARD)
			local hits, clashes = punches.step(0.03, bodies)
			return #hits, #clashes
		end
		local hits, clashes = clashesWith(function(_attacker: number, victim: Model): boolean
			return victim ~= bystander
		end)
		expect(hits).toBe(0)
		expect(clashes).toBe(1)
		-- (If they may be hit, the body counts first, as always.)
		hits, clashes = clashesWith(nil)
		expect(hits).toBe(2)
		expect(clashes).toBe(0)
	end)
end)

describe("Punches: glove clashes", function()
	local BACK = Vector3.new(0, 0, 1)
	local TWO_AT = Vector3.new(0, 0, -10)

	-- Player 1 at the middle facing -Z and player 2 ten studs ahead of them facing back: their held gloves are 6 studs
	-- apart, and each glove reaches the other body about 0.11 s into a punch.
	local function faceToFace(options: Punches.Options?): (Punches.Punches, Model, Model, { Punches.Body })
		local punches = Punches.new(GLOVE, options)
		local one, two = Instance.new("Model"), Instance.new("Model")
		return punches, one, two, { body(one, Vector3.zero), body(two, TWO_AT) }
	end

	local function punchBoth(punches: Punches.Punches, one: Model, two: Model, oneAt: number, twoAt: number)
		throw(punches, 1, one, oneAt, heldAt(Vector3.zero, FORWARD), FORWARD)
		throw(punches, 2, two, twoAt, heldAt(TWO_AT, BACK), BACK)
	end

	-- Steps on to every one of `times`, and returns every hit and every clash on the way.
	local function stepThrough(
		punches: Punches.Punches,
		bodies: { Punches.Body },
		times: { number }
	): ({ Punches.Hit }, { Punches.Clash })
		local allHits: { Punches.Hit } = {}
		local allClashes: { Punches.Clash } = {}
		for _, now in times do
			local hits, clashes = punches.step(now, bodies)
			table.move(hits, 1, #hits, #allHits + 1, allHits)
			table.move(clashes, 1, #clashes, #allClashes + 1, allClashes)
		end
		return allHits, allClashes
	end

	it("clashes two gloves that meet head on: nobody is hit, and both punches end", function()
		local punches, one, two, bodies = faceToFace()
		punchBoth(punches, one, two, 0, 0)
		local hits, clashes = punches.step(0.05, bodies)
		expect(#hits).toBe(0)
		expect(#clashes).toBe(1)
		local clash = clashes[1]
		expect(clash.attackers).toEqual({ 1, 2 })
		expect(clash.bodies[1]).toBe(one)
		expect(clash.bodies[2]).toBe(two)
		expect(clash.partners[1]).toBe(2)
		expect(clash.partners[2]).toBe(1)
		-- Where the gloves met: halfway between the players, at glove height.
		expect((clash.point - Vector3.new(0, 0.5, -5)).Magnitude < 1e-3).toBe(true)
		-- Without the clash both gloves would reach the other body by now; they spring back and hit nothing.
		local later, more = stepThrough(punches, bodies, { 0.1, 0.15, 0.2, 0.25 })
		expect(#later).toBe(0)
		expect(#more).toBe(0)
	end)

	it("lets gloves that pass side by side without touching hit both bodies, as before", function()
		local punches = Punches.new(GLOVE)
		local one, two = Instance.new("Model"), Instance.new("Model")
		-- Player 2 stands 2.2 studs to the side: the gloves pass 2.2 studs apart, just too far to touch.
		local twoAt = Vector3.new(2.2, 0, -10)
		local bodies = { body(one, Vector3.zero), body(two, twoAt) }
		throw(punches, 1, one, 0, heldAt(Vector3.zero, FORWARD), FORWARD)
		throw(punches, 2, two, 0, heldAt(twoAt, BACK), BACK)
		local hits, clashes = stepThrough(punches, bodies, { 0.05, 0.1, 0.15, 0.2, 0.25 })
		expect(#clashes).toBe(0)
		expect(#hits).toBe(2)
		local victims = { [hits[1].victim] = hits[1].attacker, [hits[2].victim] = hits[2].attacker }
		expect(victims[two]).toBe(1)
		expect(victims[one]).toBe(2)
	end)

	it("ignores a glove that is springing back: the puncher hits the body behind it", function()
		local punches, one, two, bodies = faceToFace()
		-- Player 2 punched first (and hit player 1); their glove is on its way back when player 1's goes out through it.
		throw(punches, 2, two, 0, heldAt(TWO_AT, BACK), BACK)
		stepThrough(punches, bodies, { 0.05, 0.1, 0.15, 0.2, 0.25 })
		throw(punches, 1, one, 0.3, heldAt(Vector3.zero, FORWARD), FORWARD)
		local hits, clashes = stepThrough(punches, bodies, { 0.35, 0.4, 0.45, 0.5, 0.55 })
		expect(#clashes).toBe(0)
		expect(#hits).toBe(1)
		expect(hits[1].attacker).toBe(1)
		expect(hits[1].victim).toBe(two)
	end)

	it("counts the body when a glove reaches it in the same step as it touches the other glove", function()
		local punches, one, two, bodies = faceToFace()
		throw(punches, 1, one, 0, heldAt(Vector3.zero, FORWARD), FORWARD)
		local hits, clashes = punches.step(0.1, bodies)
		expect(#hits).toBe(0)
		-- Player 2 punches back just too late: by the next step player 1's glove has reached them, though it touches
		-- their glove as well. The body was first, so it is a hit (and the game stops player 2's punch as they go down).
		throw(punches, 2, two, 0.11, heldAt(TWO_AT, BACK), BACK)
		hits, clashes = punches.step(0.12, bodies)
		expect(#clashes).toBe(0)
		expect(#hits).toBe(1)
		expect(hits[1].attacker).toBe(1)
		expect(hits[1].victim).toBe(two)
	end)

	it("clashes a glove that came out later but met the other one before it reached a body", function()
		local punches, one, two, bodies = faceToFace()
		punchBoth(punches, one, two, 0, 0.09)
		local hits, clashes = punches.step(0.1, bodies)
		expect(#hits).toBe(0)
		expect(#clashes).toBe(1)
		expect(clashes[1].attackers).toEqual({ 1, 2 })
	end)

	it("does not clash the glove of a player who was hit in that step: they go down instead", function()
		local punches, one, two, bodies = faceToFace()
		-- Player 3 punches player 2 from the side, landing in the same step as the gloves of 1 and 2 meet.
		local three = Instance.new("Model")
		local threeAt, left = Vector3.new(6, 0, -10), Vector3.new(-1, 0, 0)
		table.insert(bodies, body(three, threeAt))
		punchBoth(punches, one, two, 0, 0)
		throw(punches, 3, three, 0, heldAt(threeAt, left), left)
		local hits, clashes = punches.step(0.05, bodies)
		expect(#clashes).toBe(0)
		expect(#hits).toBe(1)
		expect(hits[1].attacker).toBe(3)
		expect(hits[1].victim).toBe(two)
	end)

	it("clashes every glove that touched another one in it, and nobody else", function()
		local punches = Punches.new(GLOVE)
		local bodies: { Punches.Body } = {}
		-- Players 1, 2 and 3 stand round a middle, 5 studs out, and all punch at it.
		for index = 1, 3 do
			local angle = math.rad(90 + 120 * (index - 1))
			local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 5
			local facing = -at.Unit
			local model = Instance.new("Model")
			table.insert(bodies, body(model, at))
			throw(punches, index, model, 0, heldAt(at, facing), facing)
		end
		-- Further away, player 4 punches a fifth body.
		local four, five = Instance.new("Model"), Instance.new("Model")
		local fourAt, left = Vector3.new(50, 0, 0), Vector3.new(-1, 0, 0)
		table.insert(bodies, body(four, fourAt))
		table.insert(bodies, body(five, Vector3.new(40, 0, 0)))
		throw(punches, 4, four, 0, heldAt(fourAt, left), left)

		local hits, clashes = punches.step(0.05, bodies)
		expect(#hits).toBe(0)
		expect(#clashes).toBe(1)
		local clash = clashes[1]
		expect(clash.attackers).toEqual({ 1, 2, 3 })
		expect((clash.point - Vector3.new(0, 0.5, 0)).Magnitude < 1e-3).toBe(true)
		for _, attacker in clash.attackers do
			local partner = clash.partners[attacker]
			expect(partner ~= attacker and table.find(clash.attackers, partner) ~= nil).toBe(true)
		end
		-- Player 4 punches on as usual.
		local later = stepThrough(punches, bodies, { 0.1, 0.15, 0.2, 0.25 })
		expect(#later).toBe(1)
		expect(later[1].attacker).toBe(4)
		expect(later[1].victim).toBe(five)
	end)

	it("brings a glove that touched only one of them into the same clash", function()
		local punches = Punches.new(GLOVE)
		local one, two, three = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		local east, west, north = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1)
		local oneAt, twoAt, threeAt = Vector3.zero, Vector3.new(9.2, 0, 0), Vector3.new(6.5, 0, 5.5)
		local bodies = { body(one, oneAt), body(two, twoAt), body(three, threeAt) }
		-- Players 1 and 2 punch head on; player 3 punches across, and their glove touches only player 2's.
		throw(punches, 1, one, 0, heldAt(oneAt, east), east)
		throw(punches, 2, two, 0, heldAt(twoAt, west), west)
		throw(punches, 3, three, 0, heldAt(threeAt, north), north)
		local hits, clashes = punches.step(0.03, bodies)
		expect(#hits).toBe(0)
		expect(#clashes).toBe(1)
		expect(clashes[1].attackers).toEqual({ 1, 2, 3 })
		-- Each one's partner is the one whose glove touched theirs (the nearest, for player 2).
		expect(clashes[1].partners[1]).toBe(2)
		expect(clashes[1].partners[2]).toBe(1)
		expect(clashes[1].partners[3]).toBe(2)
	end)

	it("lets gloves pass through each other when they may not clash", function()
		local punches, one, two, bodies = faceToFace({
			mayClash = function(_a: number, _b: number): boolean
				return false
			end,
		})
		punchBoth(punches, one, two, 0, 0)
		local hits, clashes = stepThrough(punches, bodies, { 0.05, 0.1, 0.15 })
		expect(#clashes).toBe(0)
		expect(#hits).toBe(2)
	end)

	it("keeps a clashed player in place until the glove is back and the hop has landed, with no miss lock", function()
		local punches, one, two, bodies = faceToFace()
		punchBoth(punches, one, two, 0, 0)
		punches.step(0.05, bodies)
		-- Clashed 0.05 s in; the hop (0.35 s) lasts longer than the spring back (0.25 s). A miss would have kept them
		-- until 0.7.
		expect(punches.lockedUntil(1)).toBeCloseTo(0.4)
		expect(punches.lockedUntil(2)).toBeCloseTo(0.4)
		-- A press may come a little early, for lag, but not long before they land.
		expect(throw(punches, 1, one, 0.25, heldAt(Vector3.zero, FORWARD), FORWARD)).toBe(false)
		expect(throw(punches, 1, one, 0.32, heldAt(Vector3.zero, FORWARD), FORWARD)).toBe(true)
	end)

	it("clashes again and again: there is no limit", function()
		local punches, one, two, bodies = faceToFace()
		for round = 0, 4 do
			local startAt = round * 0.5
			punchBoth(punches, one, two, startAt, startAt)
			local hits, clashes = punches.step(startAt + 0.05, bodies)
			expect(#hits).toBe(0)
			expect(#clashes).toBe(1)
		end
	end)
end)

describe("Punches: a glove that is aimed after its punch started", function()
	local LEFT = Vector3.new(-1, 0, 0)

	it("touches nothing until it is aimed, and then what was in its way at the time", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		-- Someone stands in front until 0.12 s after the press, and is far away from then on.
		local bodies = {
			movingBody(target, function(time: number): Vector3
				return if time < 0.12 then Vector3.new(0, 0, -5) else Vector3.new(40, 0, 0)
			end),
		}
		expect(punches.start(1, me, 0)).toBe(true)
		for _, now in { 0.05, 0.1, 0.15, 0.2, 0.25 } do
			expect(#punches.step(now, bodies)).toBe(0)
		end
		punches.aim(1, straight(HELD, FORWARD))
		local hits = punches.step(0.26, bodies)
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(target)
	end)

	it("does not hit somebody who only came into its way later", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		-- They step in front 0.3 s after the press: by then the glove was on its way back.
		local bodies = {
			movingBody(target, function(time: number): Vector3
				return if time >= 0.3 then Vector3.new(0, 0, -5) else Vector3.new(40, 0, 0)
			end),
		}
		punches.start(1, me, 0)
		punches.aim(1, straight(HELD, FORWARD))
		expect(#punches.step(0.34, bodies)).toBe(0)
	end)

	it("goes the whole way out again from another place, hitting nobody twice", function()
		local punches = Punches.new(GLOVE)
		local me, near, far = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		-- From where the server first sees them, the glove reaches only the near one...
		local bodies = { body(near, Vector3.new(0, 0, -7)), body(far, Vector3.new(0, 0, -15)) }
		throw(punches, 1, me, 0, HELD, FORWARD)
		local hits = punches.step(0.25, bodies)
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(near)
		-- ...but they really stood 4 studs further, and the far one was in reach too.
		punches.aim(1, straight(HELD + FORWARD * 4, FORWARD))
		hits = punches.step(0.27, bodies)
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(far)
	end)

	it("goes along with the body that holds it", function()
		local punches = Punches.new(GLOVE)
		local me, high, low = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		punches.start(1, me, 0)
		-- They are on their way up from a jump: 20 studs per second.
		punches.aim(1, {
			direction = FORWARD,
			heldAt = function(elapsed: number): Vector3
				return HELD + Vector3.yAxis * 20 * elapsed
			end,
		})
		local hits = punches.step(0.25, {
			-- By the time the glove gets there, it is over the head of one, and right at the other.
			body(low, Vector3.new(0, 0, -10)),
			body(high, Vector3.new(0, 4, -10)),
		})
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(high)
	end)

	it("only hits a body that it touches in every way it may have gone, while nobody can tell which it was", function()
		local punches = Punches.new(GLOVE)
		local me, near, aside = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		-- Held 2 studs in front of the middle of the body, up to 20 degrees more to either side.
		local function way(degrees: number): Punches.Aim
			local direction = CFrame.Angles(0, math.rad(degrees), 0) * FORWARD
			return straight(heldAt(Vector3.zero, direction), direction)
		end
		local unsure: Punches.Aim = { direction = FORWARD, heldAt = way(0).heldAt, others = { way(-20), way(20) } }
		-- One is close by, and the glove touches it either way; the other is further, and it may just miss it.
		local bodies = { body(near, Vector3.new(0, 0, -4.5)), body(aside, Vector3.new(0, 0, -9)) }
		punches.start(1, me, 0)
		punches.aim(1, unsure)
		local hits = punches.step(0.25, bodies)
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(near)
		expect(hits[1].direction).toEqual(FORWARD)
		-- It turns out to have gone straight on.
		punches.aim(1, way(0))
		hits = punches.step(0.27, bodies)
		expect(#hits).toBe(1)
		expect(hits[1].victim).toBe(aside)
	end)

	it("waits for the last of those ways, and reports where the glove went by itself", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		-- The other ways start further back, so they reach the body later.
		local late = straight(HELD - FORWARD * 3, FORWARD)
		local unsure: Punches.Aim =
			{ direction = FORWARD, heldAt = straight(HELD, FORWARD).heldAt, others = { late, late } }
		local bodies = { avatar(target, { part(Vector3.new(0, 0.5, -7), Vector3.one * 2) }) }
		punches.start(1, me, 0)
		punches.aim(1, unsure)
		expect(#punches.step(0.066, bodies)).toBe(0)
		local hits = punches.step(0.2, bodies)
		expect(#hits).toBe(1)
		expect((hits[1].position - Vector3.new(0, 0.5, -6)).Magnitude < 1e-3).toBe(true)
	end)

	it("says whether it hit somebody yet", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		expect(punches.hasHit(1)).toBe(false)
		throw(punches, 1, me, 0, HELD, FORWARD)
		expect(punches.hasHit(1)).toBe(false)
		punches.step(0.2, { body(target, Vector3.new(0, 0, -5)) })
		expect(punches.hasHit(1)).toBe(true)
	end)

	it("clashes with nobody until it is aimed, and then with a glove it met", function()
		local punches = Punches.new(GLOVE)
		local one, two = Instance.new("Model"), Instance.new("Model")
		-- Player 2 punches across the line of player 1, whose glove waits.
		local twoAt = Vector3.new(6, 0, -5)
		local bodies = { body(one, Vector3.zero), body(two, twoAt) }
		punches.start(1, one, 0)
		throw(punches, 2, two, 0, heldAt(twoAt, LEFT), LEFT)
		for _, now in { 0.05, 0.1, 0.15, 0.2 } do
			local hits, clashes = punches.step(now, bodies)
			expect(#hits).toBe(0)
			expect(#clashes).toBe(0)
		end
		punches.aim(1, straight(HELD, FORWARD))
		local hits, clashes = punches.step(0.22, bodies)
		expect(#hits).toBe(0)
		expect(#clashes).toBe(1)
		expect(clashes[1].attackers).toEqual({ 1, 2 })
	end)

	it("cannot be aimed any more once the server is done looking", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		punches.start(1, me, 0)
		punches.step(0.36, {})
		punches.aim(1, straight(HELD, FORWARD))
		expect(#punches.step(0.38, { body(target, Vector3.new(0, 0, -5)) })).toBe(0)
	end)
end)

describe("Punches: one long step of the server", function()
	it("stops the punch of somebody who was hit before their own glove got anywhere", function()
		local punches = Punches.new(GLOVE)
		local one, two = Instance.new("Model"), Instance.new("Model")
		-- Side by side, so the gloves pass each other. Player 2 pressed a moment later.
		local twoAt, back = Vector3.new(2.2, 0, -8), Vector3.new(0, 0, 1)
		local bodies = { body(one, Vector3.zero), body(two, twoAt) }
		throw(punches, 1, one, 0, heldAt(Vector3.zero, FORWARD), FORWARD)
		throw(punches, 2, two, 0.06, heldAt(twoAt, back), back)
		local hits, clashes = punches.step(0.3, bodies)
		expect(#clashes).toBe(0)
		expect(#hits).toBe(1)
		expect(hits[1].attacker).toBe(1)
		expect(hits[1].victim).toBe(two)
	end)

	it("clashes two gloves that met before they reached a body", function()
		local punches = Punches.new(GLOVE)
		local one, two = Instance.new("Model"), Instance.new("Model")
		local twoAt, back = Vector3.new(0, 0, -10), Vector3.new(0, 0, 1)
		local bodies = { body(one, Vector3.zero), body(two, twoAt) }
		throw(punches, 1, one, 0, heldAt(Vector3.zero, FORWARD), FORWARD)
		throw(punches, 2, two, 0, heldAt(twoAt, back), back)
		local hits, clashes = punches.step(0.3, bodies)
		expect(#hits).toBe(0)
		expect(#clashes).toBe(1)
	end)
end)

describe("Punches: the number a screen gives a punch", function()
	it("comes back with a hit, a clash and a punch that was stopped", function()
		local punches = Punches.new(GLOVE)
		local one, two, target = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, one, 0, HELD, FORWARD, 7)
		local hits = punches.step(0.25, { body(target, Vector3.new(0, 0, -5)) })
		expect(hits[1].press).toBe(7)

		local twoAt, back = Vector3.new(0, 0, -10), Vector3.new(0, 0, 1)
		throw(punches, 1, one, 1, heldAt(Vector3.zero, FORWARD), FORWARD, 8)
		throw(punches, 2, two, 1, heldAt(twoAt, back), back, 31)
		local _, clashes = punches.step(1.05, { body(one, Vector3.zero), body(two, twoAt) })
		expect(clashes[1].attackers).toEqual({ 1, 2 })
		expect(clashes[1].presses).toEqual({ 8, 31 })

		throw(punches, 1, one, 2, HELD, FORWARD, 9)
		expect(punches.cancel(1)).toBe(9)
		expect(punches.cancel(1)).toBeNil()
	end)

	it("is 0 for a test fighter, whose punch no screen asked for", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		throw(punches, 1, me, 0, HELD, FORWARD)
		expect(punches.step(0.25, { body(target, Vector3.new(0, 0, -5)) })[1].press).toBe(0)
	end)
end)
