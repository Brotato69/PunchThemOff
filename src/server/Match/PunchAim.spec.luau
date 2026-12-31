--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PunchAim = require(script.Parent.PunchAim)
local Punches = require(script.Parent.Punches)
local Turning = require(script.Parent.Turning)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local GLOVE: Config.GloveSettings = table.clone(Config.glove)
GLOVE.extendTime = 0.25
GLOVE.settleSeconds = 0.35
GLOVE.settleStuds = 5.5

local GRAVITY = 196.2
local WALK_SPEED = 16
-- How far a runner has come, at least, since the moment the server sees them in.
local AHEAD = 16 * 0.17
local ME = 1
local NORTH = Vector3.new(0, 0, -1)
local EAST = Vector3.new(1, 0, 0)

-- What else the server sees of a body: nothing special unless said.
type More = {
	speed: number?,
	rising: number?,
	turning: number?,
	steering: Vector3?,
	air: PunchAim.Air?,
	hold: Turning.Hold?,
}

-- A body at `position` that holds its glove 2 studs in front of its middle, and half a stud above it.
local function seen(position: Vector3, facing: Vector3, more: More?): PunchAim.Sighting
	local extra: More = more or {}
	return {
		position = position,
		facing = facing,
		held = position + facing * 2 + Vector3.yAxis * 0.5,
		speed = extra.speed or 0,
		rising = extra.rising or 0,
		turning = extra.turning or 0,
		steering = extra.steering or Vector3.zero,
		air = extra.air,
		hold = extra.hold or "Free",
	}
end

local function expectNear(actual: Vector3, expected: Vector3)
	expect((actual - expected).Magnitude < 1e-3).toBe(true)
end

-- Turned away from north by this many degrees, to the east.
local function turned(degrees: number): Vector3
	local angle = math.rad(degrees)
	return Vector3.new(math.sin(angle), 0, -math.cos(angle))
end

-- A player on their own screen, seen by the server 0.2 seconds late. They start where the world does, facing north.
type Runner = {
	-- They steer this way (in degrees from north to the east; nil: not at all) for so long.
	run: (seconds: number, steers: number?) -> (),
	-- From now on their body faces this way (degrees), whichever way they steer: they locked their mouse.
	lockMouse: (degrees: number) -> (),
	-- They press punch: they stop dead, on their own screen. Returns how the server sends their glove out.
	press: () -> Punches.Aim?,
	-- What the server looks at after that, step by step, until it aims the glove anew (nil: it never does).
	look: (hasHit: boolean?) -> Punches.Aim?,
	-- Where they really are, and how they face.
	place: () -> Vector3,
	facing: () -> Vector3,
}

local function newRunner(aims: PunchAim.PunchAim): Runner
	local step, turnRate = 1 / 60, 8.6
	local now, place, facing = 0, Vector3.zero, 0
	local steering: number? = nil
	local hold: Turning.Hold = "Free"
	local locked = false
	local past: { PunchAim.Sighting } = {}
	local function tick()
		now += step
		local speed, turning = 0, 0
		if hold == "Free" and steering ~= nil then
			speed = WALK_SPEED
			place += turned(steering) * WALK_SPEED * step
			if not locked then
				local left = (steering - facing + 180) % 360 - 180
				turning = math.rad(math.abs(left)) * turnRate
				facing = steering - left * math.exp(-turnRate * step)
			end
		end
		table.insert(past, seen(place, turned(facing), { speed = speed, turning = turning }))
		local sighting = table.clone(past[math.max(#past - 12, 1)])
		sighting.steering = if steering ~= nil then turned(steering) else Vector3.zero
		sighting.hold = hold
		aims.see(ME, now, sighting)
	end
	return {
		run = function(seconds: number, steers: number?)
			steering = steers
			for _ = 1, math.round(seconds / step) do
				tick()
			end
		end,
		lockMouse = function(degrees: number)
			locked, facing = true, degrees
		end,
		press = function(): Punches.Aim?
			hold = "Locked"
			return aims.pressed(ME, now)
		end,
		look = function(hasHit: boolean?): Punches.Aim?
			for _ = 1, 24 do
				tick()
				local aim = aims.look(ME, now, hasHit == true)
				if aim ~= nil then
					return aim
				end
			end
			return nil
		end,
		place = function(): Vector3
			return place
		end,
		facing = function(): Vector3
			return turned(facing)
		end,
	}
end

-- A runner who has walked and turned before. They face north again, and stand still.
local function newKnownRunner(aims: PunchAim.PunchAim): Runner
	local runner = newRunner(aims)
	runner.run(0.5)
	runner.run(0.7, 90)
	runner.run(0.7, 0)
	runner.run(0.5)
	return runner
end

-- How far apart two directions are, in degrees.
local function apart(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

describe("PunchAim: where a glove goes out from", function()
	it("sends the glove of somebody who stands still out at once, and leaves it at that", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local place = Vector3.new(5, 3, 5)
		aims.see(ME, 0, seen(place, NORTH))
		local aim = aims.pressed(ME, 0)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.direction).toEqual(NORTH)
		for step = 1, 25 do
			local now = step / 60
			aims.see(ME, now, seen(place, NORTH))
			expect(aims.look(ME, now, false)).toBeNil()
		end
		expectNear(aim.heldAt(0), Vector3.new(5, 3.5, 3))
		expectNear(aim.heldAt(0.25), Vector3.new(5, 3.5, 3))
	end)

	it("sends a runner's glove out from where they are by now, and once more from where they came to a stop", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local running: More = { speed = 16, steering = NORTH }
		aims.see(ME, 0, seen(Vector3.zero, NORTH, running))
		local first = aims.pressed(ME, 0)
		assert(first ~= nil, "it goes out at once")
		expectNear(first.heldAt(0), Vector3.new(0, 0.5, -2 - AHEAD))
		expectNear(first.heldAt(0.25), Vector3.new(0, 0.5, -2 - AHEAD))
		-- The server sees them run on for 0.2 s, though they stopped when they pressed.
		for step = 1, 10 do
			local now = step / 50
			aims.see(ME, now, seen(NORTH * 16 * now, NORTH, if step < 10 then running else { steering = NORTH }))
			local again = aims.look(ME, now, false)
			if step < 10 then
				expect(again).toBeNil()
			else
				assert(again ~= nil, "they stopped")
				expect(again.direction).toEqual(NORTH)
				expectNear(again.heldAt(0), Vector3.new(0, 0.5, -5.2))
				expectNear(again.heldAt(0.25), Vector3.new(0, 0.5, -5.2))
			end
		end
	end)

	it("leaves it at the first way out when a runner stopped right there", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH }))
		expect(aims.pressed(ME, 0)).never.toBeNil()
		aims.see(ME, 0.15, seen(NORTH * 2.5, NORTH))
		expect(aims.look(ME, 0.15, false)).toBeNil()
	end)

	it("counts only as far as a runner can have come", function()
		-- They let go of the stick 0.1 s before they pressed, and the server still sees them run.
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH }))
		aims.see(ME, 0.1, seen(NORTH * 1.6, NORTH, { speed = 16 }))
		local first = aims.pressed(ME, 0.1)
		assert(first ~= nil, "it goes out at once")
		expectNear(first.heldAt(0.1), Vector3.new(0, 0.5, -2 - 1.6 - 16 * 0.07))

		-- They steer, but something holds them back.
		aims.see(2, 0, seen(Vector3.zero, NORTH, { speed = 1, steering = NORTH }))
		local pushing = aims.pressed(2, 0)
		assert(pushing ~= nil, "it goes out at once")
		expectNear(pushing.heldAt(0.1), Vector3.new(0, 0.5, -2))

		-- A cheater's computer says that they go faster than anybody can walk.
		aims.see(3, 0, seen(Vector3.zero, NORTH, { speed = 500, steering = NORTH }))
		local cheating = aims.pressed(3, 0)
		assert(cheating ~= nil, "it goes out at once")
		expectNear(cheating.heldAt(0.1), Vector3.new(0, 0.5, -2 - AHEAD))
	end)

	it("lets somebody in the air slide on for a moment, as they do on their own screen", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local air: PunchAim.Air = { since = 0.9, speed = 53 }
		aims.see(ME, 0.8, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH }))
		aims.see(ME, 1, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH, air = air }))
		local first = aims.pressed(ME, 1)
		assert(first ~= nil, "it goes out at once")
		-- They slow down evenly: after half the time, three quarters of the way is behind them.
		local slide = 16 * 0.054
		expect(first.heldAt(0).Z).toBeCloseTo(-2 - AHEAD, 3)
		expect(first.heldAt(0.054).Z).toBeCloseTo(-2 - AHEAD - slide * 0.75, 3)
		expect(first.heldAt(0.2).Z).toBeCloseTo(-2 - AHEAD - slide, 3)
		-- The same once the server has seen where they ended up.
		aims.see(ME, 1.3, seen(NORTH * 4.2, NORTH, { air = air }))
		local again = aims.look(ME, 1.3, false)
		assert(again ~= nil, "they stopped")
		expect(again.heldAt(0).Z).toBeCloseTo(-2 - 4.2 + slide, 3)
		expect(again.heldAt(0.2).Z).toBeCloseTo(-2 - 4.2, 3)
	end)

	it("lets them slide on no longer than until they land", function()
		-- They press 0.03 s before the end of a normal jump (it lasts 0.54 s).
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local speed = 53
		local air: PunchAim.Air = { since = 1, speed = speed }
		local pressAt = 1 + 2 * speed / GRAVITY - 0.03
		aims.see(ME, 0.9, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH }))
		aims.see(ME, pressAt, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH, air = air }))
		local first = aims.pressed(ME, pressAt)
		assert(first ~= nil, "it goes out at once")
		local slid = 16 * (0.03 - 0.03 * 0.03 / (2 * 0.108))
		expect(first.heldAt(0).Z).toBeCloseTo(-2 - AHEAD, 3)
		expect(first.heldAt(0.03).Z).toBeCloseTo(-2 - AHEAD - slid, 3)
		expect(first.heldAt(0.2).Z).toBeCloseTo(-2 - AHEAD - slid, 3)
		-- And not at all for somebody who had landed already, though the server still sees them in the air.
		aims.see(2, 0.9, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH }))
		aims.see(2, 1.5, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH, air = air }))
		aims.see(2, 1.6, seen(Vector3.zero, NORTH, { speed = 16, steering = NORTH }))
		local landed = aims.pressed(2, 1.6)
		assert(landed ~= nil, "it goes out at once")
		expect(landed.heldAt(0).Z).toBeCloseTo(-2 - AHEAD, 3)
		expect(landed.heldAt(0.2).Z).toBeCloseTo(-2 - AHEAD, 3)
	end)

	it("lets the glove of somebody who is turning wait until they face the right way", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { speed = 16, turning = 6 }))
		expect(aims.pressed(ME, 0)).toBeNil()
		aims.see(ME, 0.1, seen(EAST, turned(60), { speed = 16, turning = 6 }))
		expect(aims.look(ME, 0.1, false)).toBeNil()
		aims.see(ME, 0.2, seen(EAST * 2, EAST))
		local aim = aims.look(ME, 0.2, false)
		assert(aim ~= nil, "they stopped")
		expect(aim.direction).toEqual(EAST)
		expectNear(aim.heldAt(0.1), Vector3.new(4, 0.5, 0))
	end)

	it("lets the glove wait too when its player steers another way than they are seen facing", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { speed = 16, steering = EAST }))
		expect(aims.pressed(ME, 0)).toBeNil()
		-- Also when they let go of the stick just before they pressed.
		aims.see(2, 0, seen(Vector3.zero, NORTH, { speed = 16, steering = EAST }))
		aims.see(2, 0.1, seen(NORTH, NORTH, { speed = 16 }))
		expect(aims.pressed(2, 0.1)).toBeNil()
		-- What they steered long ago has been seen by now.
		aims.see(3, 0, seen(Vector3.zero, NORTH, { steering = EAST }))
		aims.see(3, 0.4, seen(Vector3.zero, NORTH))
		expect(aims.pressed(3, 0.4)).never.toBeNil()
	end)

	it("does not take a body that has yet to set off for one that has stopped", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { steering = EAST }))
		expect(aims.pressed(ME, 0)).toBeNil()
		for _, now in { 0.05, 0.1 } do
			aims.see(ME, now, seen(Vector3.zero, NORTH, { steering = EAST }))
			expect(aims.look(ME, now, false)).toBeNil()
		end
		aims.see(ME, 0.15, seen(EAST, turned(70), { speed = 16, turning = 5, steering = EAST }))
		expect(aims.look(ME, 0.15, false)).toBeNil()
		aims.see(ME, 0.2, seen(EAST * 1.5, EAST, { steering = EAST }))
		local aim = aims.look(ME, 0.2, false)
		assert(aim ~= nil, "they stopped")
		expect(aim.direction).toEqual(EAST)
	end)

	it("sends the glove of somebody who pushes against another player out at once", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { steering = NORTH }))
		expect(aims.pressed(ME, 0)).never.toBeNil()
	end)

	it("counts the first steps of somebody who is still seen standing", function()
		-- They tap a key, or keep it down, for so long; then they press.
		for _, case in { { steers = 0.05, waits = 0 }, { steers = 0.13, waits = 0 }, { steers = 0.1, waits = 0.05 } } do
			local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
			local runner = newKnownRunner(aims)
			runner.run(case.steers, 0)
			runner.run(case.waits)
			local first = runner.press()
			assert(first ~= nil, "it goes out at once")
			for _, elapsed in { 0, 0.1, 0.25 } do
				local held = runner.place() + runner.facing() * 2 + Vector3.yAxis * 0.5
				expect((first.heldAt(elapsed) - held).Magnitude < 0.05).toBe(true)
			end
			-- And that was right: there is nothing to put right once the server has seen it.
			expect(runner.look()).toBeNil()
		end
	end)

	it("counts them too when it sees somebody set off very late", function()
		-- They stood still for long, so the server sees nothing of it for 0.45 s.
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		for step = 1, 60 do
			local now = step / 60
			aims.see(ME, now, seen(Vector3.zero, NORTH, { steering = if now > 0.7 then NORTH else nil }))
		end
		local aim = aims.pressed(ME, 1)
		assert(aim ~= nil, "it goes out at once")
		expect(math.abs(aim.heldAt(0).Z - (-2 - 0.3 * WALK_SPEED)) < 0.3).toBe(true)
		-- It does not go back to where they were first seen when the time is up.
		aims.see(ME, 1.36, seen(Vector3.zero, NORTH))
		expect(aims.look(ME, 1.36, false)).toBeNil()
	end)

	it("counts no steps of somebody who cannot walk", function()
		-- Something holds them back: they have pushed against it for longer than the server can be late.
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		for step = 1, 60 do
			aims.see(ME, step / 60, seen(Vector3.zero, NORTH, { steering = NORTH }))
		end
		local pushing = aims.pressed(ME, 1)
		assert(pushing ~= nil, "it goes out at once")
		expectNear(pushing.heldAt(0.1), Vector3.new(0, 0.5, -2))

		-- Their last punch still kept them in place until just now.
		for step = 1, 60 do
			local now = step / 60
			local more: More = { steering = NORTH, hold = if now < 0.95 then "Locked" else "Free" }
			aims.see(2, now, seen(Vector3.zero, NORTH, more))
		end
		local again = aims.pressed(2, 1)
		assert(again ~= nil, "it goes out at once")
		expect(again.heldAt(0.1).Z < -2.5 and again.heldAt(0.1).Z > -3.5).toBe(true)
	end)

	it("lets nobody go further than what stands in their way", function()
		local asked: { Vector3 } = {}
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED, function(id: number, from: Vector3, way: Vector3): Vector3
			expect(id).toBe(ME)
			expectNear(from, Vector3.zero)
			table.insert(asked, way)
			return way.Unit * 0.5
		end)
		local runner = newKnownRunner(PunchAim.new(GLOVE, GRAVITY, WALK_SPEED))
		expect(runner.place().Magnitude > 1).toBe(true)
		-- Somebody who set off just now, and a runner.
		for _, speed in { 0, 16 } do
			aims.see(ME, 0, seen(Vector3.zero, NORTH))
			aims.see(ME, 0.3, seen(Vector3.zero, NORTH))
			aims.see(ME, 0.4, seen(Vector3.zero, NORTH, { speed = speed, steering = NORTH }))
			local aim = aims.pressed(ME, 0.4)
			assert(aim ~= nil, "it goes out at once")
			expectNear(aim.heldAt(0), Vector3.new(0, 0.5, -2.5))
			aims.forget(ME)
		end
		expect(#asked).toBe(2)
		expectNear(asked[1], NORTH * 1.6)
		expectNear(asked[2], NORTH * 1.6)
	end)

	it("goes by what it sees when the time is up, and looks no more", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local running: More = { speed = 16, turning = 6, steering = EAST }
		aims.see(ME, 0, seen(Vector3.zero, NORTH, running))
		expect(aims.pressed(ME, 0)).toBeNil()
		aims.see(ME, 0.34, seen(EAST * 5, turned(80), running))
		expect(aims.look(ME, 0.34, false)).toBeNil()
		aims.see(ME, 0.36, seen(EAST * 5.2, turned(85), running))
		local aim = aims.look(ME, 0.36, false)
		assert(aim ~= nil, "the time is up")
		expectNear(aim.direction, turned(85))
		aims.see(ME, 0.4, seen(EAST * 6, EAST))
		expect(aims.look(ME, 0.4, false)).toBeNil()
	end)

	it("sends no glove out from far away from where its player was seen at the press", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH))
		local first = aims.pressed(ME, 0)
		assert(first ~= nil, "it goes out at once")
		-- A cheater presses first, and then jumps next to somebody 18 studs away.
		aims.see(ME, 0.1, seen(NORTH * 18, NORTH))
		local aim = aims.look(ME, 0.1, false)
		assert(aim ~= nil, "they are somewhere else")
		expectNear(aim.heldAt(0.1), Vector3.new(0, 0.5, -7.5))
		expectNear(first.heldAt(0.1), Vector3.new(0, 0.5, -7.5))
	end)

	it("lets a punch that hit somebody hit nobody on another side", function()
		for _, case in { { degrees = 20, again = true }, { degrees = 40, again = false } } do
			local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
			aims.see(ME, 0, seen(Vector3.zero, NORTH))
			expect(aims.pressed(ME, 0)).never.toBeNil()
			aims.see(ME, 0.1, seen(Vector3.zero, turned(case.degrees)))
			expect(aims.look(ME, 0.1, true) ~= nil).toBe(case.again)
		end
	end)

	it("aims one punch anew at most twice", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.zero, NORTH))
		aims.pressed(ME, 0)
		local again = 0
		for step = 1, 5 do
			local now = step * 0.05
			aims.see(ME, now, seen(Vector3.zero, turned(20 * step)))
			if aims.look(ME, now, false) ~= nil then
				again += 1
			end
		end
		expect(again).toBe(2)
	end)

	it("knows nothing about a player it never saw, or has forgotten", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		expect(aims.pressed(ME, 0)).toBeNil()
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { turning = 6 }))
		aims.pressed(ME, 0)
		aims.forget(ME)
		expect(aims.look(ME, 0.4, false)).toBeNil()
	end)
end)

describe("PunchAim: a player who turns", function()
	it("sends the glove out at once the way they face by now, not the way they are still seen", function()
		for _, seconds in { 0.1, 0.15, 0.2, 0.3 } do
			local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
			local runner = newKnownRunner(aims)
			runner.run(seconds, 90)
			local aim = runner.press()
			assert(aim ~= nil, "it goes out at once")
			expect(apart(aim.direction, runner.facing()) < 1).toBe(true)
			-- The body turned round with it, and so did the glove it holds.
			local held = aim.heldAt(0) - aim.direction * 2 - Vector3.yAxis * 0.5
			expect((held - runner.place()).Magnitude < 0.6).toBe(true)
			-- It may be a little further round, or a little less.
			local others = aim.others
			assert(others ~= nil and #others == 2, "it cannot be sure to the degree")
			local left, right = apart(others[1].direction, aim.direction), apart(others[2].direction, aim.direction)
			expect(left).toBeCloseTo(right, 3)
			expect(apart(others[1].direction, others[2].direction)).toBeCloseTo(left + right, 3)
			for _, other in others do
				expectNear(other.heldAt(0) - other.direction * 2 - Vector3.yAxis * 0.5, held)
			end
		end
	end)

	it("aims the glove once more for certain when the server has seen where they stopped", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local runner = newKnownRunner(aims)
		runner.run(0.15, 90)
		local first = runner.press()
		assert(first ~= nil and first.others ~= nil, "it goes out at once, but not for certain")
		local aim = runner.look()
		assert(aim ~= nil, "they stopped")
		expect(aim.others).toBeNil()
		expect(apart(aim.direction, runner.facing()) < 0.1).toBe(true)
		expectNear(aim.heldAt(0), runner.place() + runner.facing() * 2 + Vector3.yAxis * 0.5)
		expect(runner.look()).toBeNil()
	end)

	it("counts how far a runner came both before and after they turned", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local runner = newKnownRunner(aims)
		runner.run(0.6, 0)
		runner.run(0.1, 90)
		local aim = runner.press()
		assert(aim ~= nil, "it goes out at once")
		-- The server sees them 0.2 s back, and counts on 0.17 s: they are at most the rest further.
		local place = aim.heldAt(0) - aim.direction * 2 - Vector3.yAxis * 0.5
		expect((place - runner.place()).Magnitude < 0.03 * WALK_SPEED + 0.1).toBe(true)
	end)

	it("lets the glove wait while nobody can say which way round they go", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local runner = newKnownRunner(aims)
		runner.run(0.05, 180)
		expect(runner.press()).toBeNil()
		local aim = runner.look()
		assert(aim ~= nil, "they stopped")
		expect(apart(aim.direction, runner.facing()) < 0.1).toBe(true)
	end)

	it("goes by the way the body is seen facing when it does not turn as they steer", function()
		-- They locked their mouse: they run sideways, and still face north.
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local runner = newRunner(aims)
		runner.lockMouse(0)
		runner.run(0.5)
		runner.run(0.6, 90)
		-- The server only sees that it was wrong about them.
		expect(runner.press()).toBeNil()

		local later = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local second = newRunner(later)
		second.lockMouse(0)
		second.run(0.5)
		second.run(0.8, 90)
		second.run(0.1, -90)
		local aim = second.press()
		assert(aim ~= nil, "by now it knows how they turn")
		expect(apart(aim.direction, NORTH) < 0.1).toBe(true)
		expect(aim.others).toBeNil()
	end)

	it("remembers how a player's body turns when they get a new one, but not which way it faced", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local runner = newKnownRunner(aims)
		aims.startOver(ME)
		runner.run(0.1, 90)
		expect(runner.press()).toBeNil()

		local again = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local second = newRunner(again)
		second.lockMouse(0)
		second.run(0.5)
		second.run(0.8, 90)
		again.startOver(ME)
		second.run(0.4)
		second.run(0.12, 90)
		local aim = second.press()
		assert(aim ~= nil, "it knows how they turn")
		expect(apart(aim.direction, NORTH) < 0.1).toBe(true)

		-- Somebody who left is forgotten altogether.
		local gone = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local third = newRunner(gone)
		third.lockMouse(0)
		third.run(0.5)
		third.run(0.8, 90)
		gone.forget(ME)
		third.run(0.4)
		third.run(0.12, 90)
		local wrong = third.press()
		assert(wrong ~= nil, "it takes them to turn along, as anybody else")
		expect(apart(wrong.direction, NORTH) > 30).toBe(true)
	end)
end)

describe("PunchAim: how high a glove goes out", function()
	-- Roblox's normal jump: 53 studs per second upwards at first, down again after 0.54 s.
	local JUMP = 53

	local function height(secondsInAir: number): number
		return JUMP * secondsInAir - GRAVITY * secondsInAir * secondsInAir / 2
	end

	-- A jump that Roblox pushed for `pushed` seconds too long: it goes up at full speed for that long first. With 0.08
	-- seconds it goes 11.4 studs up instead of 7.2, and lasts 0.69 seconds instead of 0.54. Returns how high it is, and how
	-- fast it goes up then.
	local function pushedJump(secondsInAir: number, pushed: number): (number, number)
		local free = math.max(secondsInAir - pushed, 0)
		return JUMP * secondsInAir - GRAVITY * free * free / 2, JUMP - GRAVITY * free
	end

	it("goes up and down with a jump, though the server still sees the body on the ground", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local air: PunchAim.Air = { since = 1, speed = JUMP }
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1.1, seen(Vector3.new(0, 3, 0), NORTH, { air = air }))
		local aim = aims.pressed(ME, 1.1)
		assert(aim ~= nil, "it goes out at once")
		for _, elapsed in { 0, 0.1, 0.25 } do
			expect(aim.heldAt(elapsed).Y).toBeCloseTo(3.5 + height(0.1 + elapsed), 3)
		end
	end)

	it("is back at standing height as soon as they have landed", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local air: PunchAim.Air = { since = 1, speed = JUMP }
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1.4, seen(Vector3.new(0, 9, 0), NORTH, { air = air }))
		local aim = aims.pressed(ME, 1.4)
		assert(aim ~= nil, "it goes out at once")
		-- The server hears that they landed, and still sees them come down.
		aims.see(ME, 1.54, seen(Vector3.new(0, 7, 0), NORTH))
		expect(aim.heldAt(0.1).Y).toBeCloseTo(3.5 + height(0.5), 3)
		expect(aim.heldAt(0.15).Y).toBeCloseTo(3.5, 3)
		expect(aim.heldAt(0.25).Y).toBeCloseTo(3.5, 3)
	end)

	it("is at standing height for somebody who just landed, though the server still sees them in the air", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 0.5, seen(Vector3.new(0, 9, 0), NORTH, { air = { since = 0.1, speed = JUMP } }))
		aims.see(ME, 0.65, seen(Vector3.new(0, 6, 0), NORTH))
		local aim = aims.pressed(ME, 0.65)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0.1).Y).toBeCloseTo(3.5, 3)
	end)

	it("keeps the height for the way out that is followed anew", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local air: PunchAim.Air = { since = 1, speed = JUMP }
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH, { speed = 16, steering = NORTH }))
		aims.see(ME, 1.1, seen(Vector3.new(0, 3, -3), NORTH, { speed = 16, steering = NORTH, air = air }))
		aims.pressed(ME, 1.1)
		aims.see(ME, 1.3, seen(Vector3.new(0, 7, -6), NORTH, { air = air }))
		local aim = aims.look(ME, 1.3, false)
		assert(aim ~= nil, "they stopped")
		expectNear(aim.heldAt(0.2), Vector3.new(0, 3.5 + height(0.3), -8))
	end)

	it("counts a jump the server hears about just after the press", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1, seen(Vector3.new(0, 3, 0), NORTH))
		local aim = aims.pressed(ME, 1)
		assert(aim ~= nil, "it goes out at once")
		aims.see(ME, 1.05, seen(Vector3.new(0, 3, 0), NORTH, { air = { since = 1.03, speed = JUMP } }))
		expect(aim.heldAt(0.02).Y).toBeCloseTo(3.5, 3)
		expect(aim.heldAt(0.13).Y).toBeCloseTo(3.5 + height(0.1), 3)
	end)

	it("goes as high as the jump really goes, though the server has not even seen the top of it", function()
		for _, pushed in { 0, 0.04, 0.08, 0.12 } do
			local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
			local air: PunchAim.Air = { since = 1, speed = JUMP }
			aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
			-- The server sees them 0.2 s back: on their way up, just after the push.
			for step = 0, 18 do
				local seconds = step / 50
				local height_, rising = 0, 0
				if seconds > 0.2 then
					height_, rising = pushedJump(seconds - 0.2, pushed)
				end
				local more: More = { air = air, rising = rising }
				aims.see(ME, 1 + seconds, seen(Vector3.new(0, 3 + height_, 0), NORTH, more))
			end
			local aim = aims.pressed(ME, 1.36)
			assert(aim ~= nil, "it goes out at once")
			for _, elapsed in { 0, 0.1, 0.2, 0.25 } do
				local expected = 3.5 + math.max((pushedJump(0.36 + elapsed, pushed)), 0)
				expect(aim.heldAt(elapsed).Y).toBeCloseTo(expected, 3)
			end
		end
	end)

	it("knows how high a jump went from its top too, when the server did not see how fast it rose", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local air: PunchAim.Air = { since = 1, speed = JUMP }
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		for step = 0, 28 do
			local seconds = step / 50
			local height_ = if seconds > 0.2 then pushedJump(seconds - 0.2, 0.08) else 0
			-- The last thing it sees is a flicker: slowly up, though they are coming down already.
			local more: More = { air = air, rising = if step == 28 then 3 else 0 }
			aims.see(ME, 1 + seconds, seen(Vector3.new(0, 3 + height_, 0), NORTH, more))
		end
		local aim = aims.pressed(ME, 1.56)
		assert(aim ~= nil, "it goes out at once")
		local expected = 3.5 + pushedJump(0.6, 0.08)
		expect(math.abs(aim.heldAt(0.04).Y - expected) < 0.1).toBe(true)
	end)

	it("does not take the end of a high jump for the start of the next", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local first: PunchAim.Air = { since = 1, speed = JUMP }
		local second: PunchAim.Air = { since = 1.72, speed = JUMP }
		-- A high jump from 1 to 1.69, and right after it a normal one. The server hears of them at once, and sees them
		-- 0.2 s later.
		local function onScreen(at: number): (number, number)
			if at >= second.since then
				return pushedJump(at - second.since, 0)
			elseif at > first.since and at < 1.69 then
				return pushedJump(at - first.since, 0.08)
			end
			return 0, 0
		end
		for step = 0, 60 do
			local now = 0.92 + step / 50
			local air = if now >= second.since then second elseif now >= 1 and now < 1.69 then first else nil
			local height_, rising = onScreen(now - 0.2)
			aims.see(ME, now, seen(Vector3.new(0, 3 + height_, 0), NORTH, { air = air, rising = rising }))
		end
		local aim = aims.pressed(ME, 2.12)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0).Y).toBeCloseTo(3.5 + height(0.4), 3)
		expect(aim.heldAt(0.1).Y).toBeCloseTo(3.5 + height(0.5), 3)
	end)

	it("waits at standing height for word of the landing, but falls on with somebody who jumped off an edge", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1.5, seen(Vector3.new(0, 8, 0), NORTH, { air = { since = 1, speed = JUMP } }))
		local aim = aims.pressed(ME, 1.5)
		assert(aim ~= nil, "it goes out at once")
		-- A normal jump is over after 0.54 s.
		expect(aim.heldAt(0.08).Y).toBeCloseTo(3.5, 3)
		-- Still no word of a landing: there was no floor.
		expect(aim.heldAt(0.2).Y).toBeCloseTo(3.5 + height(0.7), 3)
	end)

	it("falls with somebody who walked off an edge, once the server sees them fall", function()
		-- They leave the edge at 1, and the server sees it 0.2 s later.
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local air: PunchAim.Air = { since = 1, speed = JUMP }
		local function fallen(at: number): number
			return GRAVITY * math.max(at - 1, 0) ^ 2 / 2
		end
		for step = 0, 40 do
			local now = 0.9 + step / 50
			local position = Vector3.new(0, 3 - fallen(now - 0.2), 0)
			aims.see(ME, now, seen(position, NORTH, { air = if now >= 1 then air else nil }))
			if step == 15 then
				-- Still seen near the edge, so it could be a jump just as well: most are.
				local early = aims.pressed(ME, now)
				assert(early ~= nil, "it goes out at once")
				expect(early.heldAt(0).Y).toBeCloseTo(3.5 + height(now - 1), 3)
			end
		end
		local aim = aims.pressed(ME, 1.7)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0).Y).toBeCloseTo(3.5 - fallen(1.7), 3)
		expect(aim.heldAt(0.1).Y).toBeCloseTo(3.5 - fallen(1.8), 3)
	end)

	it("follows the ground under somebody who did not jump", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		aims.see(ME, 0, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1, seen(Vector3.new(0, 5, 0), NORTH))
		local aim = aims.pressed(ME, 1)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0.1).Y).toBeCloseTo(5.5, 3)
	end)
end)

describe("PunchAim with Punches", function()
	it("hits who a turning player faced when they pressed, and not who they were seen facing", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local punches = Punches.new(GLOVE)
		local me, north, east = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
		local function standingAt(model: Model, place: Vector3): Punches.Body
			return {
				kind = "Target",
				model = model,
				during = function(_from: number, _to: number): { Vector3 }
					return { place }
				end,
			}
		end
		local bodies = { standingAt(north, NORTH * 6), standingAt(east, EAST * 6) }
		-- They turned from one to the other just before they pressed. The server sees that happen 0.2 s later.
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { steering = EAST }))
		expect(punches.start(ME, me, 0, 1)).toBe(true)
		expect(aims.pressed(ME, 0)).toBeNil()
		local victims: { Model } = {}
		for step = 1, 25 do
			local now = step / 60
			local turning = now > 0.1 and now < 0.2
			local facing = if now <= 0.1 then NORTH elseif turning then turned(900 * (now - 0.1)) else EAST
			aims.see(ME, now, seen(Vector3.zero, facing, { turning = if turning then 15 else 0 }))
			local aim = aims.look(ME, now, punches.hasHit(ME))
			if aim ~= nil then
				punches.aim(ME, aim)
			end
			for _, hit in punches.step(now, bodies) do
				table.insert(victims, hit.victim)
			end
		end
		expect(victims).toEqual({ east })
	end)

	it("hits who a turning player has close in front of them at once", function()
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local punches = Punches.new(GLOVE)
		local runner = newKnownRunner(aims)
		runner.run(0.15, 90)
		local me, target = Instance.new("Model"), Instance.new("Model")
		local place = runner.place() + runner.facing() * 4
		local body: Punches.Body = {
			kind = "Target",
			model = target,
			during = function(_from: number, _to: number): { Vector3 }
				return { place }
			end,
		}
		punches.start(ME, me, 0, 1)
		punches.aim(ME, runner.press() :: Punches.Aim)
		local hits = punches.step(0.06, { body })
		expect(#hits).toBe(1)
		expect(apart(hits[1].direction, runner.facing()) < 1).toBe(true)
	end)

	-- A runner punches with a target `studs` in front of where the server sees them. They really are 3 studs further, and
	-- the server sees them come to a stop there after 0.2 s. Returns how often the target is hit, and when first.
	local function runAndPunch(studs: number): (number, number?)
		local aims = PunchAim.new(GLOVE, GRAVITY, WALK_SPEED)
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		local body: Punches.Body = {
			kind = "Target",
			model = target,
			during = function(_from: number, _to: number): { Vector3 }
				return { NORTH * studs }
			end,
		}
		local hits = 0
		local firstAt: number? = nil
		local function look(now: number, position: Vector3, more: More?)
			aims.see(ME, now, seen(position, NORTH, more))
			local again = aims.look(ME, now, punches.hasHit(ME))
			if again ~= nil then
				punches.aim(ME, again)
			end
			local found = #punches.step(now, { body })
			if found > 0 then
				hits += found
				firstAt = firstAt or now
			end
		end
		local running: More = { speed = 16, steering = NORTH }
		aims.see(ME, 0, seen(Vector3.zero, NORTH, running))
		expect(punches.start(ME, me, 0, 1)).toBe(true)
		punches.aim(ME, aims.pressed(ME, 0) :: Punches.Aim)
		for step = 1, 11 do
			look(step / 60, NORTH * 16 * step / 60, running)
		end
		for step = 12, 25 do
			look(step / 60, NORTH * 3)
		end
		return hits, firstAt
	end

	-- A glove reaches 10 studs from the middle of the body, and it and the target are round (1 and 1.5 studs).
	it("hits who a runner has in front of them at once, though the server still sees them further back", function()
		local hits, at = runAndPunch(10)
		expect(hits).toBe(1)
		assert(at ~= nil, "the target was hit")
		expect(at < 0.12).toBe(true)
	end)

	it("hits who a runner could only just reach once the server has seen where they stood", function()
		local hits, at = runAndPunch(15.2)
		expect(hits).toBe(1)
		assert(at ~= nil, "the target was hit")
		expect(at > 0.19 and at < 0.25).toBe(true)
	end)

	it("gives a runner no extra reach", function()
		expect((runAndPunch(15.8))).toBe(0)
	end)
end)

describe("the settings of the second look", function()
	it("never outlast the time the referee gives a runner to come to a stop", function()
		-- Otherwise a glove could be aimed from a place the referee is about to put its player back from.
		expect(Config.referee.punchSettleSeconds >= Config.glove.settleSeconds).toBe(true)
	end)

	it("leave a runner room enough, but no more than they can run in that time", function()
		local studs = 16 * Config.glove.settleSeconds
		expect(Config.glove.settleStuds <= studs).toBe(true)
		expect(Config.glove.settleStuds >= studs * 0.8).toBe(true)
	end)
end)
