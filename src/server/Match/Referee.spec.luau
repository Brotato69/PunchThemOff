--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Referee = require(script.Parent.Referee)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SETTINGS: Config.RefereeSettings = {
	checkSeconds = 0.1,
	punchMoveStuds = 2.5,
	punchRiseStuds = 2.5,
	punchSettleSeconds = 0.35,
	punchEdgeSeconds = 0.05,
	speedFactor = 1.5,
	speedWindowSeconds = 2,
	teleportStuds = 20,
	teleportSeconds = 0.5,
	punchBlockSeconds = 1,
	groundMarginStuds = 3,
	holdAirSeconds = 2,
	fallingSpeed = 12,
	holdMaxSeconds = 3,
}
local WALK = 16
local ME = 1

local function standing(position: Vector3, lockedUntil: number?): Referee.Observation
	return {
		position = position,
		grounded = true,
		fallSpeed = 0,
		serverControlled = false,
		punchLockedUntil = lockedUntil,
	}
end

local function inAir(position: Vector3, fallSpeed: number, lockedUntil: number?): Referee.Observation
	return {
		position = position,
		grounded = false,
		fallSpeed = fallSpeed,
		serverControlled = false,
		punchLockedUntil = lockedUntil,
	}
end

-- Looks at one fighter.
local function look(referee: Referee.Referee, now: number, seen: Referee.Observation): { Referee.Verdict }
	return referee.check(now, { [ME] = seen })
end

-- Walks a fighter along X at `speed` studs a second from `from` seconds to `to`, looking every 0.1 s. Returns every
-- verdict given.
local function walk(referee: Referee.Referee, from: number, to: number, speed: number): { Referee.Verdict }
	local verdicts: { Referee.Verdict } = {}
	local now = from
	while now <= to + 1e-6 do
		for _, verdict in look(referee, now, standing(Vector3.new(speed * now, 0, 0))) do
			table.insert(verdicts, verdict)
		end
		now += 0.1
	end
	return verdicts
end

describe("Referee", function()
	-- The heights a jump goes through, 0.1 s apart (Roblox's normal jump: 7.2 studs, up and down in 0.54 s).
	local JUMP = { 0, 4.3, 6.7, 7.1, 5.5, 2, 0 }

	it("puts a fighter who walks on while their glove is out back to where they should have stopped", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0, Vector3.zero)
		for step = 1, 4 do
			expect(#look(referee, 0.1 * step, standing(Vector3.new(1.6 * step, 0, 0), 0.7))).toBe(0)
		end
		local verdicts = look(referee, 0.5, standing(Vector3.new(8, 0, 0), 0.7))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].action).toBe("PutBack")
		expect(verdicts[1].reason).toBe("MovedWhilePunching")
		-- Where they were 0.3 s after the press: an honest player stands still from there on.
		expect(verdicts[1].position).toEqual(Vector3.new(4.8, 0, 0))
	end)

	it("lets a fighter who pressed while running come to a stop, however late the server sees it", function()
		-- Measured in Studio: the server sees the body run on for 0.15 to 0.25 s after the press reached it.
		for _, runsFor in { 0.1, 0.15, 0.2, 0.25 } do
			local referee = Referee.new(SETTINGS, WALK)
			look(referee, 0, standing(Vector3.zero))
			referee.punched(ME, 0.03, Vector3.new(0.5, 0, 0))
			for step = 1, 7 do
				local at = 0.1 * step
				local x = 0.5 + WALK * math.min(at - 0.03, runsFor)
				expect(#look(referee, at, standing(Vector3.new(x, 0, 0), 0.73))).toBe(0)
			end
		end
	end)

	it("lets the body of a runner who punched during a hiccup catch up", function()
		-- Seen in Studio: the server saw the player stand still for a second while they ran, and then all of it at once.
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0.05, Vector3.zero)
		for step, x in { 0, 10.8, 14.2, 15.6, 15.6, 15.6 } do
			expect(#look(referee, 0.1 * step, standing(Vector3.new(x, 0, 0), 0.75))).toBe(0)
		end
	end)

	it("puts back a fighter who leaps away once they stood still for their punch", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0, Vector3.zero)
		for step = 1, 3 do
			expect(#look(referee, 0.1 * step, standing(Vector3.zero, 0.7))).toBe(0)
		end
		local verdicts = look(referee, 0.4, standing(Vector3.new(10, 0, 0), 0.7))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("MovedWhilePunching")
		expect(verdicts[1].position).toEqual(Vector3.zero)
		-- No new punch for a moment.
		expect(referee.mayPunch(ME, 1.3, Vector3.zero)).toBe(false)
		expect(referee.mayPunch(ME, 1.5, Vector3.zero)).toBe(true)
	end)

	it("puts back a teleport right after the press, and only to where they came from", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0, Vector3.zero)
		local verdicts = look(referee, 0.1, standing(Vector3.new(30, 0, 0), 0.7))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("Teleported")
		expect(verdicts[1].position).toEqual(Vector3.zero)
		-- Back there, with the punch they threw still going on: nothing more to put right.
		for step = 2, 8 do
			expect(#look(referee, 0.1 * step, standing(Vector3.zero, 0.7))).toBe(0)
		end
	end)

	it("puts back a fighter who jumps while their glove is out", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0, Vector3.zero)
		for step = 1, 3 do
			expect(#look(referee, 0.1 * step, standing(Vector3.zero, 0.7))).toBe(0)
		end
		local verdicts = look(referee, 0.4, inAir(Vector3.new(0, 4.3, 0), -33, 0.7))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("MovedWhilePunching")
	end)

	it("lets a jump that started before the punch finish", function()
		-- The server sees the jump start this long after the press reached it (they jumped, then pressed).
		for _, startsAt in { 0, 0.1, 0.2, 0.25 } do
			local referee = Referee.new(SETTINGS, WALK)
			look(referee, 0, standing(Vector3.zero))
			referee.punched(ME, 0, Vector3.zero)
			for step = 1, 7 do
				local at = 0.1 * step
				local height = JUMP[math.clamp(math.round((at - startsAt) * 10) + 1, 1, #JUMP)]
				local before = JUMP[math.clamp(math.round((at - startsAt) * 10), 1, #JUMP)]
				local seen = inAir(Vector3.new(0, height, 0), (before - height) * 10, 0.7)
				expect(#look(referee, at, seen)).toBe(0)
			end
		end
	end)

	it("allows a little drift, the last moment of a punch, and walking once it is over", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0, Vector3.zero)
		for step = 1, 3 do
			expect(#look(referee, 0.1 * step, standing(Vector3.zero, 0.7))).toBe(0)
		end
		-- A little drift while it is out.
		expect(#look(referee, 0.5, standing(Vector3.new(2, 0, 0), 0.7))).toBe(0)
		-- The screen ended the lock a moment before the server did.
		expect(#look(referee, 0.67, standing(Vector3.new(3, 0, 0), 0.7))).toBe(0)
		-- The punch is over: walking is free again.
		expect(#look(referee, 0.8, standing(Vector3.new(5, 0, 0), nil))).toBe(0)
	end)

	it("never judges a fighter the server moves itself, and starts afresh after", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		referee.punched(ME, 0, Vector3.zero)
		-- Thrown by a punch: limp, far away, flying, even while their own punch was out.
		local thrown: Referee.Observation = {
			position = Vector3.new(30, 6, 0),
			grounded = false,
			fallSpeed = 0,
			serverControlled = true,
			punchLockedUntil = 0.7,
		}
		for step = 1, 30 do
			expect(#look(referee, 0.1 * step, thrown)).toBe(0)
		end
		-- Standing again, far from where they were: no teleport.
		expect(#look(referee, 3.1, standing(Vector3.new(40, 0, 0)))).toBe(0)
		expect(referee.mayPunch(ME, 3.1, Vector3.new(40, 0, 0))).toBe(true)
	end)

	it("puts a teleport back at once, and blocks punching for a moment", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		local verdicts = look(referee, 0.1, standing(Vector3.new(30, 0, 0)))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("Teleported")
		expect(verdicts[1].position).toEqual(Vector3.zero)
		expect(referee.mayPunch(ME, 0.5, Vector3.zero)).toBe(false)
		expect(referee.mayPunch(ME, 1.2, Vector3.zero)).toBe(true)
	end)

	it("lets nobody punch right after a teleport, even before the next look puts them back", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		expect(referee.mayPunch(ME, 0.05, Vector3.new(30, 0, 0))).toBe(false)
		-- As far as anyone may be seen to move in a moment (a bad connection) is fine.
		expect(referee.mayPunch(ME, 0.05, Vector3.new(19, 0, 0))).toBe(true)
		-- Asking changes nothing about what the next look sees.
		expect(#look(referee, 0.1, standing(Vector3.new(1.6, 0, 0)))).toBe(0)
		-- Somebody nobody judges (in the lobby) may punch from anywhere.
		expect(referee.mayPunch(2, 0.1, Vector3.new(500, 0, 0))).toBe(true)
	end)

	it("puts back a teleport that the server sees smoothed out over a few frames", function()
		local referee = Referee.new(SETTINGS, WALK)
		local verdicts: { Referee.Verdict } = {}
		for step, x in { 0, 0, 8, 16, 24, 30 } do
			for _, verdict in look(referee, step * 0.1, standing(Vector3.new(x, 0, 0))) do
				table.insert(verdicts, verdict)
			end
		end
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("Teleported")
		expect(verdicts[1].position).toEqual(Vector3.zero)
	end)

	it("lets a fighter walk at full speed, and puts back one who is too fast", function()
		local referee = Referee.new(SETTINGS, WALK)
		expect(#walk(referee, 0, 4, WALK)).toBe(0)

		local fast = Referee.new(SETTINGS, WALK)
		local verdicts = walk(fast, 0, 1.5, WALK * 2)
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("TooFast")
		-- Back to where they were when the stretch being judged started.
		expect(verdicts[1].position).toEqual(Vector3.zero)
	end)

	it("does not put back a fighter whose movement arrives in one go after a lag spike", function()
		local referee = Referee.new(SETTINGS, WALK)
		-- Walking for a second...
		expect(#walk(referee, 0, 1, WALK)).toBe(0)
		-- ...then nothing arrives for 0.9 seconds...
		for step = 1, 8 do
			expect(#look(referee, 1 + step * 0.1, standing(Vector3.new(WALK, 0, 0)))).toBe(0)
		end
		-- ...and then all of it at once.
		expect(#look(referee, 1.9, standing(Vector3.new(WALK * 1.9, 0, 0)))).toBe(0)
	end)

	it("takes over a fighter hanging in the air, and gives them back once they stand", function()
		local referee = Referee.new(SETTINGS, WALK)
		local over = Vector3.new(40, 2, 0)
		local held: Referee.Verdict? = nil
		for step = 0, 25 do
			for _, verdict in look(referee, step * 0.1, inAir(over, 0)) do
				held = verdict
			end
		end
		expect(held).never.toBeNil()
		expect((held :: Referee.Verdict).action).toBe("Hold")
		expect(referee.isHolding(ME)).toBe(true)
		expect(referee.mayPunch(ME, 2.6, Vector3.new(40, 0, 0))).toBe(false)

		-- The server drops them onto a tile.
		local verdicts = look(referee, 2.7, standing(Vector3.new(40, -5, 0)))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].action).toBe("Release")
		expect(referee.isHolding(ME)).toBe(false)
	end)

	it("never takes over a fighter who jumps again and again, or really falls", function()
		local referee = Referee.new(SETTINGS, WALK)
		local now = 0
		for _ = 1, 10 do
			-- About half a second in the air, then a moment on the ground.
			for _ = 1, 5 do
				expect(#look(referee, now, inAir(Vector3.zero, 0))).toBe(0)
				now += 0.1
			end
			expect(#look(referee, now, standing(Vector3.zero))).toBe(0)
			now += 0.1
		end
		for _ = 1, 30 do
			expect(#look(referee, now, inAir(Vector3.zero, 40))).toBe(0)
			now += 0.1
		end
	end)

	it("gives a held fighter back after a while even if nothing seems to hold them up", function()
		local referee = Referee.new(SETTINGS, WALK)
		for step = 0, 22 do
			look(referee, step * 0.1, inAir(Vector3.zero, 0))
		end
		expect(referee.isHolding(ME)).toBe(true)
		expect(#look(referee, 4, inAir(Vector3.zero, 0))).toBe(0)
		local verdicts = look(referee, 5.5, inAir(Vector3.zero, 0))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].reason).toBe("HeldLongEnough")
	end)

	it("gives a held fighter back when they are no longer in the fight", function()
		local referee = Referee.new(SETTINGS, WALK)
		for step = 0, 22 do
			look(referee, step * 0.1, inAir(Vector3.zero, 0))
		end
		local verdicts = referee.check(2.4, {})
		expect(#verdicts).toBe(1)
		expect(verdicts[1].action).toBe("Release")
		expect(referee.isHolding(ME)).toBe(false)
	end)

	it("gives the screen a moment to hear it was put back, then puts it back again if it did not listen", function()
		local referee = Referee.new(SETTINGS, WALK)
		look(referee, 0, standing(Vector3.zero))
		expect(#look(referee, 0.1, standing(Vector3.new(30, 0, 0)))).toBe(1)
		-- Still far away while the message travels: no new verdict.
		expect(#look(referee, 0.3, standing(Vector3.new(30, 0, 0)))).toBe(0)
		-- Still there after that: back again.
		local verdicts = look(referee, 0.7, standing(Vector3.new(30, 0, 0)))
		expect(#verdicts).toBe(1)
		expect(verdicts[1].position).toEqual(Vector3.zero)
	end)
end)
