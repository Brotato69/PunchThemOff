--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Turning = require(script.Parent.Turning)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- How fast a body turns on its player's screen, and how late the server sees it (as measured in Studio).
local TURN_RATE = 8.6
local LATE = 0.2
local STEP = 1 / 60

-- The flat way this many degrees round from north, to the east.
local function way(degrees: number): Vector3
	local angle = math.rad(degrees)
	return Vector3.new(math.sin(angle), 0, -math.cos(angle))
end

-- How far apart two ways are, in degrees.
local function apart(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end

-- How the player's camera works: their body turns as they steer, or it faces where they look.
type Camera = "Free" | "Locked"

type World = {
	-- Lets time go by: the player steers this way (degrees; nil: not at all), and looks that way (nil: as before).
	run: (seconds: number, steers: number?, looks: number?) -> (),
	-- Something keeps the body from turning from now on, or no more.
	hold: (hold: Turning.Hold) -> (),
	-- Something pushes the body round.
	push: (degrees: number) -> (),
	setCamera: (camera: Camera) -> (),
	-- From now on the server sees nothing new for so many seconds, and then everything at once.
	hiccup: (seconds: number) -> (),
	-- The way the body really faces.
	real: () -> Vector3,
}

-- A player on their own screen, seen by the server a moment late. It starts facing north.
local function newWorld(turning: Turning.Turning, late: number?, rate: number?): World
	local now, facing, looking = 0, 0, 0
	local hold: Turning.Hold = "Free"
	local camera: Camera = "Free"
	local past: { { at: number, facing: number } } = {}
	local delay = late or LATE
	local stuckAt, stuckUntil = 0, 0
	return {
		run = function(seconds: number, steers: number?, looks: number?)
			local from = looking
			local steps = math.round(seconds / STEP)
			for step = 1, steps do
				now += STEP
				if looks ~= nil then
					looking = from + (looks - from) * step / steps
				end
				if hold == "Free" and camera == "Locked" then
					facing = looking
				elseif hold == "Free" and steers ~= nil then
					local left = (steers - facing + 180) % 360 - 180
					facing = steers - left * math.exp(-(rate or TURN_RATE) * STEP)
				end
				table.insert(past, { at = now, facing = facing })
				local seen = past[1].facing
				local heardAt = if now < stuckUntil then stuckAt else now
				for _, moment in past do
					if moment.at <= heardAt - delay then
						seen = moment.facing
					end
				end
				-- (While the server holds the body, it sees it as it is.)
				turning.see(
					now,
					way(if hold == "Held" then facing else seen),
					if steers ~= nil then way(steers) else Vector3.zero,
					hold
				)
			end
		end,
		hold = function(value: Turning.Hold)
			hold = value
		end,
		push = function(degrees: number)
			facing += degrees
		end,
		setCamera = function(value: Camera)
			camera = value
			looking = facing
		end,
		hiccup = function(seconds: number)
			stuckAt, stuckUntil = now, now + seconds
		end,
		real = function(): Vector3
			return way(facing)
		end,
	}
end

-- A player who has walked and turned before: they face north, and stand still.
local function newPlayer(late: number?, rate: number?): (Turning.Turning, World)
	local turning = Turning.new()
	local world = newWorld(turning, late, rate)
	world.run(0.5)
	world.run(0.8, 90)
	world.run(0.8, 0)
	world.run(0.5)
	return turning, world
end

-- A player with their mouse locked, once the server has found that out. They look north, and stand still.
local function newLockedPlayer(): (Turning.Turning, World)
	local turning = Turning.new()
	local world = newWorld(turning)
	world.setCamera("Locked")
	world.run(0.5)
	world.run(1, 90)
	world.run(0.5)
	expect(turning.follows()).toBe(false)
	return turning, world
end

local function expectKnown(turning: Turning.Turning, world: World)
	local facing, doubt = turning.facing()
	assert(facing ~= nil, "it knows which way the body faces")
	expect(apart(facing, world.real()) <= math.deg(doubt) + 1).toBe(true)
end

describe("Turning: a body that turns as its player steers", function()
	it("is taken to do so from the very first turn", function()
		local turning = Turning.new()
		local world = newWorld(turning)
		world.run(0.4)
		world.run(0.1, 90)
		expect(turning.follows()).toBe(true)
		expectKnown(turning, world)
	end)

	it("knows which way the body faces all through a turn, long before the server sees it", function()
		for _, seconds in { 0.05, 0.1, 0.15, 0.2, 0.3, 0.6 } do
			local turning, world = newPlayer()
			world.run(seconds, 90)
			expectKnown(turning, world)
			-- (The server still sees it face north.)
			local facing = turning.facing()
			expect(apart(facing :: Vector3, world.real()) < 1).toBe(true)
		end
	end)

	it("doubts less the further the turn has come", function()
		local turning, world = newPlayer()
		local before = math.huge
		for _ = 1, 5 do
			world.run(0.07, 90)
			local _, doubt = turning.facing()
			expect(doubt < before).toBe(true)
			before = doubt
		end
		world.run(1, 90)
		local _, doubt = turning.facing()
		expect(math.deg(doubt) < 0.1).toBe(true)
	end)

	it("is right within its doubt about a body on a slow screen, which turns faster", function()
		for _, seconds in { 0.05, 0.1, 0.2, 0.3 } do
			local turning, world = newPlayer(LATE, 10.3)
			world.run(seconds, 120)
			expectKnown(turning, world)
		end
	end)

	it("follows a player who keeps steering another way", function()
		local turning, world = newPlayer()
		for index, steers in { 60, -50, 130, 10, 200, 90, 170, 60 } do
			world.run(0.1 + 0.03 * (index % 4), steers)
			expectKnown(turning, world)
		end
	end)

	it("works for whatever the server sees 0.1 to 0.5 seconds late", function()
		for _, late in { 0.11, 0.15, 0.25, 0.35, 0.48 } do
			local turning, world = newPlayer(late)
			world.run(0.12, 100)
			expectKnown(turning, world)
			world.run(0.15, -60)
			expectKnown(turning, world)
			world.run(0.7, -60)
			expectKnown(turning, world)
			expect(turning.follows()).toBe(true)
		end
	end)

	it("knows that it does not turn while a punch keeps it in place, and turns on after it", function()
		local turning, world = newPlayer()
		world.run(0.1, 90)
		world.hold("Locked")
		world.run(0.6, 90)
		expectKnown(turning, world)
		local facing, doubt = turning.facing()
		expect(apart(facing :: Vector3, way(90)) > 30).toBe(true)
		-- By now the server has seen it stand there.
		expect(doubt).toBe(0)
		world.hold("Free")
		world.run(0.1, 90)
		expectKnown(turning, world)
	end)

	it("stops turning when the player lets go of the stick", function()
		local turning, world = newPlayer()
		world.run(0.08, 90)
		world.run(0.1)
		expectKnown(turning, world)
		world.run(0.6)
		expectKnown(turning, world)
		local _, doubt = turning.facing()
		expect(doubt).toBe(0)
	end)

	it("does not say which way round somebody goes who turns right about, until they are nearly there", function()
		local turning, world = newPlayer()
		world.run(0.07, 179)
		expect((turning.facing())).toBeNil()
		world.run(0.13, 179)
		local facing, doubt = turning.facing()
		assert(facing ~= nil, "nearly there")
		-- Whichever way they went round.
		expect(apart(facing, way(179)) < 1).toBe(true)
		expect(math.deg(doubt) > apart(world.real(), way(179))).toBe(true)
		expectKnown(turning, world)
		world.run(1, 179)
		expectKnown(turning, world)
		local _, after = turning.facing()
		expect(math.deg(after) < 0.1).toBe(true)
	end)
end)

describe("Turning: a body that faces where the camera looks", function()
	it("is found out as soon as its player walks sideways", function()
		local turning = Turning.new()
		local world = newWorld(turning)
		world.setCamera("Locked")
		world.run(0.5)
		world.run(0.6, 90)
		-- What it sees cannot be right: it says nothing for a moment.
		expect((turning.facing())).toBeNil()
		world.run(0.2, 90)
		expect(turning.follows()).toBe(false)
		expectKnown(turning, world)
		-- It stays that way.
		for _, steers in { -90, 0, 180, 90 } do
			world.run(0.6, steers)
			expect(turning.follows()).toBe(false)
			expectKnown(turning, world)
		end
	end)

	it("is found out too when they lock their mouse later, and only step left and right quickly", function()
		for _, seconds in { 0.1, 0.15, 0.25 } do
			local turning, world = newPlayer()
			world.setCamera("Locked")
			for _ = 1, math.ceil(0.8 / seconds) do
				world.run(seconds, 90)
				world.run(seconds, -90)
			end
			expect(turning.follows()).toBe(false)
			expectKnown(turning, world)
		end
	end)

	it("faces on by what the camera turned since the server saw it", function()
		-- They swing the camera round while they walk forward, to the side, and back.
		for _, key in { 0, 45, -90, 180 } do
			local turning, world = newLockedPlayer()
			for step = 1, 24 do
				world.run(STEP, step * 3 + key, step * 3)
			end
			expectKnown(turning, world)
			-- (The server sees it more than thirty degrees back.)
			local facing = turning.facing()
			expect(apart(facing :: Vector3, world.real()) < 5).toBe(true)
			expect(turning.follows()).toBe(false)
		end
	end)

	it("does not turn when they press another key", function()
		local turning, world = newLockedPlayer()
		for _, key in { 90, 45, 0, -135, 180 } do
			world.run(0.05, key)
			local facing, doubt = turning.facing()
			expect(apart(facing :: Vector3, world.real()) < 0.1).toBe(true)
			expect(math.deg(doubt) < 0.1).toBe(true)
		end
	end)

	it("may face further on while they swing the camera round and stand still: nothing tells how far", function()
		local turning, world = newLockedPlayer()
		world.run(0.5, nil, 60)
		expectKnown(turning, world)
		local _, doubt = turning.facing()
		expect(math.deg(doubt) > 15).toBe(true)
		-- Too fast to say anything.
		world.run(0.3, nil, 240)
		expect((turning.facing())).toBeNil()
		-- And it is certain again once they stopped.
		world.run(0.5)
		expectKnown(turning, world)
		local _, after = turning.facing()
		expect(math.deg(after) < 0.1).toBe(true)
	end)

	it("is known at once in the next body", function()
		local turning = Turning.new(false)
		local world = newWorld(turning)
		world.setCamera("Locked")
		world.run(0.4)
		world.run(0.1, 90)
		expect(turning.follows()).toBe(false)
		expectKnown(turning, world)
	end)

	it("is taken to turn along again once the mouse is free, and they walked and turned for a while", function()
		local turning, world = newLockedPlayer()
		world.setCamera("Free")
		world.run(0.8, 90)
		world.run(0.8, 0)
		expect(turning.follows()).toBe(false)
		world.run(0.8, 90)
		world.run(0.8, 0)
		expect(turning.follows()).toBe(true)
		world.run(0.1, 90)
		expectKnown(turning, world)
	end)
end)

describe("Turning: what the server cannot know", function()
	it("says nothing about a body that was bumped round, until it has seen where it came to rest", function()
		local turning, world = newPlayer()
		world.push(60)
		world.run(0.25)
		expect((turning.facing())).toBeNil()
		world.run(0.6)
		expectKnown(turning, world)
		expect(turning.follows()).toBe(true)
	end)

	it("is right again about a body that was bumped round while its player walks on", function()
		local turning, world = newPlayer()
		world.run(0.6, 40)
		world.push(60)
		world.run(0.9, 40)
		expect(turning.follows()).toBe(true)
		expectKnown(turning, world)
	end)

	it("waits until it has seen a body that was knocked down get its own way again", function()
		local turning, world = newPlayer()
		world.hold("Held")
		world.push(130)
		world.run(0.6, 0)
		expect((turning.facing())).toBeNil()
		world.hold("Free")
		world.run(0.2, 0)
		expect((turning.facing())).toBeNil()
		world.run(0.2, 0)
		expectKnown(turning, world)
	end)

	it("says nothing while what it sees comes in later than it can explain", function()
		local turning = Turning.new()
		local world = newWorld(turning, 0.7)
		world.run(0.5)
		world.run(0.65, 120)
		expect((turning.facing())).toBeNil()
		expect(turning.follows()).toBe(true)
	end)

	it("puts up with a hiccup of the connection in the middle of a turn", function()
		local turning, world = newPlayer()
		world.run(0.1, 90)
		world.hiccup(0.3)
		for _, steers in { 90, -20, 60, 150 } do
			world.run(0.15, steers)
			expect(turning.follows()).toBe(true)
			expectKnown(turning, world)
		end
	end)

	it("knows nothing about a body it has only just seen", function()
		local turning = Turning.new()
		expect((turning.facing())).toBeNil()
		turning.see(0, way(0), Vector3.zero, "Free")
		expect((turning.facing())).toBeNil()
		turning.see(0.4, way(0), Vector3.zero, "Free")
		expect((turning.facing())).never.toBeNil()
	end)
end)
