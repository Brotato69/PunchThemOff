--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ReplayRules = require(script.Parent.ReplayRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local settings = Config.knockoutReplay
-- How long the falls in the game take: straight off the edge, and after tumbling over the platform first.
local SHORT, LONG = 0.46, 1.6
local HIT = 100
local AT_ONCE: ReplayRules.Takeoff = { at = HIT + 0.05, moment = 0.05 }
local BLOW: ReplayRules.Blow = { at = HIT, place = Vector3.zero, way = Vector3.xAxis, damage = 99 }

-- The times of a recording from `from` to `to` seconds after the hit, `hz` times a second.
local function times(from: number, to: number, hz: number): { number }
	local list: { number } = {}
	for step = 0, math.floor((to - from) * hz + 0.5) do
		table.insert(list, HIT + from + step / hz)
	end
	return list
end

local function recording(changes: { [string]: any }): ReplayRules.Recording
	local made: any = {
		victim = times(-0.6, 1.1, 60),
		metAt = HIT,
		puncher = times(-0.6, 1.1, 60),
		punchedAt = HIT,
		takeoff = AT_ONCE,
		landedAt = HIT + 0.66,
		landingGap = 1,
		flown = 40,
	}
	for key, value in changes do
		made[key] = value
	end
	return made
end

describe("ReplayRules.takeoff", function()
	-- When it is seen (`hz` times a second), and where it is then, along the way of the punch.
	local function seen(hz: number, at: (since: number) -> number): ({ number }, { Vector3 })
		local list = times(-0.3, 0.8, hz)
		local places: { Vector3 } = {}
		for _, time in list do
			table.insert(places, Vector3.new(at(time - HIT), 0, 0))
		end
		return list, places
	end

	it("goes on where a body flies that popped away and hung still, as fast as it flies there", function()
		-- (It flies at 40 studs a second since 0.1 seconds after the word of the hit.)
		local list, places = seen(60, function(since: number): number
			if since < 0.24 then
				return math.clamp(since / 0.04, 0, 1) * 3
			end
			return (since - 0.1) * 40
		end)
		local takeoff = ReplayRules.takeoff(list, places, BLOW, settings)
		expect(math.abs(takeoff.at - HIT - 0.24) < 0.03).toBe(true)
		expect(takeoff.moment).toBeCloseTo(takeoff.at - HIT - 0.1)
		expect(ReplayRules.momentOf(HIT + 0.6, takeoff)).toBeCloseTo(0.5)
	end)

	it("goes on right after the pop for a body that never hangs, or that only lies still much later", function()
		local function check(at: (since: number) -> number)
			local list, places = seen(60, at)
			local takeoff = ReplayRules.takeoff(list, places, BLOW, settings)
			expect(takeoff.at - HIT < Config.effects.popSeconds + 0.03).toBe(true)
			expect(takeoff.moment).toBeCloseTo(takeoff.at - HIT)
		end
		check(function(since: number): number
			return math.max(since, 0) * 40
		end)
		check(function(since: number): number
			return math.clamp(since, 0, 0.4) * 40
		end)
	end)

	it("waits for a body that never popped, and is still drawn on the puncher's side", function()
		-- (It is drawn 9 studs too far that way, then where the server had it last, and flying from 0.28 seconds on.)
		local list, places = seen(20, function(since: number): number
			if since < 0.18 then
				return -9
			end
			return if since < 0.28 then -3 else (since - 0.27) * 80
		end)
		local takeoff = ReplayRules.takeoff(list, places, BLOW, settings)
		expect(math.abs(takeoff.at - HIT - 0.3) < 0.01).toBe(true)
		expect(math.abs(takeoff.moment - 0.03) < 0.01).toBe(true)
	end)

	it("never shows a flight later than it was, when something is in the way", function()
		local list, places = seen(60, function(since: number): number
			return math.clamp(since * 90, 0, 6)
		end)
		local takeoff = ReplayRules.takeoff(list, places, BLOW, settings)
		expect(takeoff.moment <= takeoff.at - HIT).toBe(true)
	end)
end)

describe("ReplayRules.shown", function()
	local list = { HIT - 0.3, HIT - 0.2, HIT - 0.1, HIT, HIT + 0.05, HIT + 0.1, HIT + 0.25, HIT + 0.3, HIT + 0.5 }

	it("goes on with the flight after the hit, without what the screen showed in between", function()
		local numbers, moments = ReplayRules.shown(list, HIT, { at = HIT + 0.3, moment = 0.1 })
		expect(numbers).toEqual({ 1, 2, 3, 4, 8, 9 })
		for index, moment in { -0.3, -0.2, -0.1, 0, 0.1, 0.3 } do
			expect(moments[index]).toBeCloseTo(moment)
		end
		numbers, moments = ReplayRules.shown(list, HIT, AT_ONCE)
		expect(numbers).toEqual({ 1, 2, 3, 4, 5, 6, 7, 8, 9 })
		expect(moments[7]).toBeCloseTo(0.25)
	end)

	it("shows the hit when the player was where it hit them, and leaves out what they did after that", function()
		local numbers, moments = ReplayRules.shown(list, HIT - 0.2, AT_ONCE)
		expect(numbers).toEqual({ 1, 2, 5, 6, 7, 8, 9 })
		for index, moment in { -0.1, 0, 0.05, 0.1, 0.25, 0.3, 0.5 } do
			expect(moments[index]).toBeCloseTo(moment)
		end
	end)
end)

describe("ReplayRules.fault", function()
	it("shows a whole recording", function()
		expect(ReplayRules.fault(recording({}), settings)).toBeNil()
	end)

	it("shows nothing without the water, the lead-in or the end of the fall", function()
		local dry = recording({})
		dry.landedAt = nil
		expect(ReplayRules.fault(dry, settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ landingGap = settings.maxLandingGap + 1 }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ victim = times(-0.05, 1.1, 60) }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ puncher = times(-0.05, 1.1, 60) }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ puncher = times(-0.6, 0.5, 60) }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ victim = {} }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ metAt = HIT - 0.55 }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ landedAt = HIT + 0.05 }), settings)).never.toBeNil()
	end)

	it("shows a puncher who came near only just before the hit, because they are drawn late", function()
		local short = times(-0.05, 1.1, 60)
		expect(ReplayRules.fault(recording({ puncher = short, punchedAt = HIT + 0.2 }), settings)).toBeNil()
	end)

	it("minds a splash a little further away less after a hard punch", function()
		local gap = settings.maxLandingGap + 1
		expect(ReplayRules.fault(recording({ landingGap = gap, flown = 180 }), settings)).toBeNil()
		expect(ReplayRules.fault(recording({ landingGap = 60, flown = 180 }), settings)).never.toBeNil()
	end)

	it("shows nothing with a gap in the recording, but does not mind one after the splash", function()
		local gap = times(-0.6, 0.1, 60)
		for _, time in times(0.1 + settings.maxSampleGap + 0.05, 1.1, 60) do
			table.insert(gap, time)
		end
		expect(ReplayRules.fault(recording({ victim = gap }), settings)).never.toBeNil()
		expect(ReplayRules.fault(recording({ puncher = gap }), settings)).never.toBeNil()
		local late = times(-0.6, 0.7, 60)
		table.insert(late, HIT + 1.1)
		expect(ReplayRules.fault(recording({ victim = late }), settings)).toBeNil()
	end)

	it("counts the fall without the time the body hung still", function()
		local takeoff = { at = HIT + 0.62, moment = 0.05 }
		expect(ReplayRules.fault(recording({ takeoff = takeoff }), settings)).never.toBeNil()
	end)
end)

describe("ReplayRules.plan", function()
	it("never takes longer than allowed, and always keeps the whole splash", function()
		for _, seen in { 0, settings.minLeadIn, 0.3, settings.historySeconds } do
			for _, flight in { settings.minFlight, SHORT, 0.8, LONG, 5 } do
				local plan = ReplayRules.plan(seen, flight, settings)
				expect(plan.total <= settings.maxPresentation + 1e-6).toBe(true)
				expect(plan.total < 3.2 + 1e-6).toBe(true)
				expect(plan.total - plan.landsAt).toBeCloseTo(settings.splashSeconds)
				expect(plan.opensAt <= plan.hitAt and plan.hitAt < plan.fliesAt and plan.fliesAt < plan.landsAt).toBe(
					true
				)
			end
		end
	end)

	it("shows the usual fall in real slow motion", function()
		local plan = ReplayRules.plan(1, SHORT, settings)
		local early = ReplayRules.momentAt(plan, plan.fliesAt + 0.2, settings)
		local late = ReplayRules.momentAt(plan, plan.fliesAt + 0.7, settings)
		expect(math.abs((late - early) / 0.5 - settings.flightSpeed) < 0.02).toBe(true)
	end)
end)

describe("ReplayRules.momentAt", function()
	it("shows the punch, the hit and the splash when they are planned", function()
		for _, flight in { SHORT, LONG } do
			local plan = ReplayRules.plan(1, flight, settings)
			expect(ReplayRules.momentAt(plan, 0, settings)).toBeCloseTo(-settings.leadIn)
			expect(ReplayRules.momentAt(plan, plan.opensAt, settings)).toBeCloseTo(-settings.leadIn)
			expect(ReplayRules.momentAt(plan, plan.hitAt, settings)).toBeCloseTo(0)
			expect(ReplayRules.momentAt(plan, plan.landsAt, settings)).toBeCloseTo(flight)
			expect(ReplayRules.momentAt(plan, plan.landsAt - 1e-6, settings)).toBeCloseTo(flight, 4)
		end
	end)

	it("never goes back or jumps", function()
		for _, flight in { SHORT, 1, LONG } do
			local plan = ReplayRules.plan(1, flight, settings)
			local last = ReplayRules.momentAt(plan, 0, settings)
			for step = 1, 320 do
				local now = ReplayRules.momentAt(plan, step / 100, settings)
				expect(now >= last).toBe(true)
				expect(now - last < 0.04).toBe(true)
				last = now
			end
		end
	end)

	it("runs a long fall faster in the middle, and starts and ends it slowly", function()
		local plan = ReplayRules.plan(1, LONG, settings)
		local function speedAt(share: number): number
			local at = plan.fliesAt + (plan.landsAt - plan.fliesAt) * share
			return (ReplayRules.momentAt(plan, at + 0.01, settings) - ReplayRules.momentAt(plan, at, settings)) / 0.01
		end
		expect(speedAt(0) < settings.slowestSpeed * 1.2).toBe(true)
		expect(speedAt(0.98) < settings.slowestSpeed * 1.2).toBe(true)
		expect(speedAt(0.5) > 1).toBe(true)
	end)
end)

describe("ReplayRules.hurry", function()
	local plan = ReplayRules.plan(1, SHORT, settings)

	it("leaves a film alone that is over in time", function()
		expect(ReplayRules.hurry(plan, 0, plan.total)).toBe(1)
		expect(ReplayRules.hurry(plan, 1, math.huge)).toBe(1)
	end)

	it("is over just in time when everyone goes back to the lobby sooner", function()
		local left = plan.total - 0.5
		local elapsed, now = 0, 0
		while elapsed < plan.total and now < 5 do
			elapsed += ReplayRules.hurry(plan, elapsed, left - now) / 60
			now += 1 / 60
		end
		expect(math.abs(now - left) < 0.05).toBe(true)
	end)

	it("never becomes a blur", function()
		expect(ReplayRules.hurry(plan, 0, 0.1) <= 3).toBe(true)
		expect(ReplayRules.hurry(plan, 0, 0) <= 3).toBe(true)
		expect(ReplayRules.hurry(plan, 0, -1) <= 3).toBe(true)
	end)
end)

describe("ReplayRules.around", function()
	it("finds the two times around a moment", function()
		local list = { 1, 2, 4 }
		local from, to, share = ReplayRules.around(list, 3)
		expect(from).toBe(2)
		expect(to).toBe(3)
		expect(share).toBeCloseTo(0.5)
		from, to, share = ReplayRules.around(list, 2)
		expect(list[from] + (list[to] - list[from]) * share).toBeCloseTo(2)
	end)

	it("stays at the first and the last one", function()
		for _, list in { { 5 }, { 5, 6, 7 } } do
			local from, to = ReplayRules.around(list, 0)
			expect(from == 1 and to == 1).toBe(true)
			from, to = ReplayRules.around(list, 9)
			expect(from == #list and to == #list).toBe(true)
		end
	end)
end)

describe("ReplayRules.bottom", function()
	it("is the lowest corner of a box, however it is turned", function()
		local size = Vector3.new(2, 4, 1)
		expect(ReplayRules.bottom(CFrame.new(0, 10, 0), size)).toBeCloseTo(8)
		expect(ReplayRules.bottom(CFrame.new(0, 10, 0) * CFrame.Angles(0, 0, math.pi / 2), size)).toBeCloseTo(9)
		expect(ReplayRules.bottom(CFrame.new(0, 10, 0) * CFrame.Angles(math.pi / 2, 0, 0), size)).toBeCloseTo(9.5)
		local turned = CFrame.new(0, 10, 0) * CFrame.Angles(0.7, 0.3, 1.1)
		local lowest = math.huge
		for _, x in { -1, 1 } do
			for _, y in { -2, 2 } do
				for _, z in { -0.5, 0.5 } do
					lowest = math.min(lowest, (turned * Vector3.new(x, y, z)).Y)
				end
			end
		end
		expect(ReplayRules.bottom(turned, size)).toBeCloseTo(lowest)
	end)
end)
