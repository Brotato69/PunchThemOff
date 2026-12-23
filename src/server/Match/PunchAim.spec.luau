--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PunchAim = require(script.Parent.PunchAim)
local Punches = require(script.Parent.Punches)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local GLOVE: Config.GloveSettings = table.clone(Config.glove)
GLOVE.extendTime = 0.25
GLOVE.settleSeconds = 0.35
GLOVE.settleStuds = 5.5

local GRAVITY = 196.2
local ME = 1
local NORTH = Vector3.new(0, 0, -1)
local EAST = Vector3.new(1, 0, 0)

-- What else the server sees of a body: nothing special unless said.
type More = { speed: number?, turning: number?, steering: Vector3?, air: PunchAim.Air? }

-- A body at `position` that holds its glove 2 studs in front of its middle, and half a stud above it.
local function seen(position: Vector3, facing: Vector3, more: More?): PunchAim.Sighting
	local extra: More = more or {}
	return {
		position = position,
		facing = facing,
		held = position + facing * 2 + Vector3.yAxis * 0.5,
		speed = extra.speed or 0,
		turning = extra.turning or 0,
		steering = extra.steering or Vector3.zero,
		air = extra.air,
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

describe("PunchAim: where a glove goes out from", function()
	it("sends the glove of somebody who stands still out at once, and leaves it at that", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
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

	it("takes a runner's glove along with their body, and aims it anew from where they came to a stop", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
		local running: More = { speed = 16, steering = NORTH }
		aims.see(ME, 0, seen(Vector3.zero, NORTH, running))
		local first = aims.pressed(ME, 0)
		assert(first ~= nil, "it goes out at once")
		-- The server sees them run on for 0.2 s, though they stopped when they pressed.
		for step = 1, 10 do
			local now = step / 50
			aims.see(ME, now, seen(NORTH * 16 * now, NORTH, if step < 10 then running else { steering = NORTH }))
			local again = aims.look(ME, now, false)
			if step < 10 then
				expect(again).toBeNil()
				expectNear(first.heldAt(now), Vector3.new(0, 0.5, -2 - 16 * now))
			else
				assert(again ~= nil, "they stopped")
				expect(again.direction).toEqual(NORTH)
				expectNear(again.heldAt(0), Vector3.new(0, 0.5, -5.2))
				expectNear(again.heldAt(0.25), Vector3.new(0, 0.5, -5.2))
			end
		end
		-- Halfway between two looks it is halfway between the two places.
		expectNear(first.heldAt(0.05), Vector3.new(0, 0.5, -2.8))
	end)

	it("lets the glove of somebody who is turning wait until they face the right way", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { steering = NORTH }))
		expect(aims.pressed(ME, 0)).never.toBeNil()
	end)

	it("goes by what it sees when the time is up, and looks no more", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
			local aims = PunchAim.new(GLOVE, GRAVITY)
			aims.see(ME, 0, seen(Vector3.zero, NORTH))
			expect(aims.pressed(ME, 0)).never.toBeNil()
			aims.see(ME, 0.1, seen(Vector3.zero, turned(case.degrees)))
			expect(aims.look(ME, 0.1, true) ~= nil).toBe(case.again)
		end
	end)

	it("aims one punch anew at most twice", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
		expect(aims.pressed(ME, 0)).toBeNil()
		aims.see(ME, 0, seen(Vector3.zero, NORTH, { turning = 6 }))
		aims.pressed(ME, 0)
		aims.forget(ME)
		expect(aims.look(ME, 0.4, false)).toBeNil()
	end)
end)

describe("PunchAim: how high a glove goes out", function()
	-- Roblox's normal jump: 53 studs per second upwards at first, down again after 0.54 s.
	local JUMP = 53

	local function height(secondsInAir: number): number
		return JUMP * secondsInAir - GRAVITY * secondsInAir * secondsInAir / 2
	end

	it("goes up and down with a jump, though the server still sees the body on the ground", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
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
		local aims = PunchAim.new(GLOVE, GRAVITY)
		aims.see(ME, 0, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 0.5, seen(Vector3.new(0, 9, 0), NORTH, { air = { since = 0.1, speed = JUMP } }))
		aims.see(ME, 0.65, seen(Vector3.new(0, 6, 0), NORTH))
		local aim = aims.pressed(ME, 0.65)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0.1).Y).toBeCloseTo(3.5, 3)
	end)

	it("keeps the height for the way out that is followed anew", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
		local air: PunchAim.Air = { since = 1, speed = JUMP }
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH, { speed = 16, steering = NORTH }))
		aims.see(ME, 1.1, seen(Vector3.new(0, 3, -3), NORTH, { speed = 16, steering = NORTH, air = air }))
		aims.pressed(ME, 1.1)
		aims.see(ME, 1.3, seen(Vector3.new(0, 7, -6), NORTH, { air = air }))
		local aim = aims.look(ME, 1.3, false)
		assert(aim ~= nil, "they stopped")
		expectNear(aim.heldAt(0.05), Vector3.new(0, 3.5 + height(0.15), -8))
	end)

	it("counts a jump the server hears about just after the press", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1, seen(Vector3.new(0, 3, 0), NORTH))
		local aim = aims.pressed(ME, 1)
		assert(aim ~= nil, "it goes out at once")
		aims.see(ME, 1.05, seen(Vector3.new(0, 3, 0), NORTH, { air = { since = 1.03, speed = JUMP } }))
		expect(aim.heldAt(0.02).Y).toBeCloseTo(3.5, 3)
		expect(aim.heldAt(0.13).Y).toBeCloseTo(3.5 + height(0.1), 3)
	end)

	it("falls with somebody who walked off an edge", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
		aims.see(ME, 0.9, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1.1, seen(Vector3.new(0, 3, 0), NORTH, { air = { since = 1, speed = 0 } }))
		local aim = aims.pressed(ME, 1.1)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0.1).Y).toBeCloseTo(3.5 - GRAVITY * 0.04 / 2, 3)
	end)

	it("follows the ground under somebody who did not jump", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
		aims.see(ME, 0, seen(Vector3.new(0, 3, 0), NORTH))
		aims.see(ME, 1, seen(Vector3.new(0, 5, 0), NORTH))
		local aim = aims.pressed(ME, 1)
		assert(aim ~= nil, "it goes out at once")
		expect(aim.heldAt(0.1).Y).toBeCloseTo(5.5, 3)
	end)
end)

describe("PunchAim with Punches", function()
	it("hits who a turning player faced when they pressed, and not who they were seen facing", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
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

	it("hits who a runner had in front of them once, though the server first saw them out of reach", function()
		local aims = PunchAim.new(GLOVE, GRAVITY)
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		-- The runner is seen 3 studs back. From there the glove would stop short of the target: it reaches 10 studs, and
		-- the two are round (1 and 1.5 studs).
		local body: Punches.Body = {
			kind = "Target",
			model = target,
			during = function(_from: number, _to: number): { Vector3 }
				return { NORTH * 14 }
			end,
		}
		local hits = 0
		local function look(now: number, position: Vector3, more: More?)
			aims.see(ME, now, seen(position, NORTH, more))
			local again = aims.look(ME, now, punches.hasHit(ME))
			if again ~= nil then
				punches.aim(ME, again)
			end
			hits += #punches.step(now, { body })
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
		expect(hits).toBe(1)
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
