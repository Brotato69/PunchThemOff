--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	startSlack = 0.1,
	runSlack = 0.5,
	missRecovery = 0.2,
	heldDistance = 2,
	heldHeight = 0.5,
	hitRadius = 1,
	bodyRadius = 1.5,
	bodyBelow = 3,
	bodyAbove = 2.5,
	standardMiddle = 3,
}

local FORWARD = Vector3.new(0, 0, -1)
local HELD = Vector3.new(0, 0.5, -2)

local function body(model: Model, ...: Vector3): Punches.Body
	return { model = model, positions = { ... } }
end

describe("Punches", function()
	it("hits a body in front once the glove reaches it", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		expect(punches.start(1, me, 0, HELD, FORWARD)).toBe(true)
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
		punches.start(1, me, 0, HELD, FORWARD)
		local bodies = { body(target, Vector3.new(0, 0, -5)) }
		expect(#punches.step(0.1, bodies)).toBe(1)
		expect(#punches.step(0.2, bodies)).toBe(0)
	end)

	it("never hits the puncher", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		expect(#punches.step(0.25, { body(me, Vector3.new(0, 0, -5)) })).toBe(0)
	end)

	it("does not hit on the way back", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		expect(#punches.step(0.3, {})).toBe(0)
		-- Someone stepping in front while the glove springs back is not hit.
		expect(#punches.step(0.4, { body(target, Vector3.new(0, 0, -5)) })).toBe(0)
	end)

	it("counts a hit where the body was a moment ago (lag forgiveness)", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		-- Now the body is off to the side, but a moment ago it was right in front.
		local hits = punches.step(0.25, { body(target, Vector3.new(0, 0, -6), Vector3.new(6, 0, -6)) })
		expect(#hits).toBe(1)
	end)

	it("refuses a new punch until the glove is back", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		expect(punches.start(1, me, 0, HELD, FORWARD)).toBe(true)
		punches.landed(1)
		expect(punches.isPunching(1, 0.3)).toBe(true)
		expect(punches.start(1, me, 0.3, HELD, FORWARD)).toBe(false)
		expect(punches.start(1, me, 0.45, HELD, FORWARD)).toBe(true)
		expect(punches.isPunching(1, 1)).toBe(false)
	end)

	it("says how long a punch keeps the player in place: longer while it has hit nothing", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		expect(punches.lockedUntil(1)).toBeNil()
		punches.start(1, me, 10, HELD, FORWARD)
		expect(punches.lockedUntil(1)).toBeCloseTo(10.7)
		punches.landed(1)
		expect(punches.lockedUntil(1)).toBeCloseTo(10.5)
	end)

	it("keeps a player whose punch missed waiting a moment longer", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		expect(punches.start(1, me, 0, HELD, FORWARD)).toBe(true)
		expect(#punches.step(0.3, {})).toBe(0)
		expect(punches.start(1, me, 0.45, HELD, FORWARD)).toBe(false)
		expect(punches.start(1, me, 0.6, HELD, FORWARD)).toBe(true)
	end)

	it("lets a player whose punch hit punch again as soon as the glove is back", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		local hits = punches.step(0.25, { body(target, Vector3.new(0, 0, -6)) })
		expect(#hits).toBe(1)
		punches.landed(1)
		expect(punches.start(1, me, 0.4, HELD, FORWARD)).toBe(true)
	end)

	it("judges every punch on its own: a hit before does not excuse a miss now", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		punches.landed(1)
		expect(punches.start(1, me, 0.5, HELD, FORWARD)).toBe(true)
		expect(punches.start(1, me, 0.95, HELD, FORWARD)).toBe(false)
		expect(punches.start(1, me, 1.1, HELD, FORWARD)).toBe(true)
	end)

	it("lets nobody punch faster than one punch per glove cycle by asking early every time", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		-- A cheater asks to punch a hundred times a second for 10 seconds, and every punch hits.
		local started = 0
		for step = 0, 1000 do
			if punches.start(1, me, step / 100, HELD, FORWARD) then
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
			expect(punches.start(1, me, now, HELD, FORWARD)).toBe(true)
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
			expect(punches.start(1, me, now, HELD, FORWARD)).toBe(true)
			punches.landed(1)
			now += 0.41
		end
		expect(punches.start(1, me, now, HELD, FORWARD)).toBe(false)
		-- ...but after a short pause the player may press early again.
		expect(punches.start(1, me, now + 1, HELD, FORWARD)).toBe(true)
		punches.landed(1)
		expect(punches.start(1, me, now + 1.41, HELD, FORWARD)).toBe(true)
	end)

	it("hits nothing more with a punch that was stopped", function()
		local punches = Punches.new(GLOVE)
		local me, target = Instance.new("Model"), Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		punches.cancel(1)
		expect(#punches.step(0.2, { body(target, Vector3.new(0, 0, -5)) })).toBe(0)
		-- The glove still has to come back before the next punch.
		expect(punches.start(1, me, 0.2, HELD, FORWARD)).toBe(false)
	end)

	it("lets a forgotten player punch again at once", function()
		local punches = Punches.new(GLOVE)
		local me = Instance.new("Model")
		punches.start(1, me, 0, HELD, FORWARD)
		punches.forget(1)
		expect(punches.start(1, me, 0.1, HELD, FORWARD)).toBe(true)
	end)
end)
