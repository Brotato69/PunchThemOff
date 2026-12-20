--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ParkRules = require(script.Parent.ParkRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local TARGET: Config.ParkTarget = {
	lane = Vector2.new(4, 2),
	swing = 10,
	swingSeconds = 4,
	start = 0,
	points = 1,
	golden = false,
}

describe("ParkRules.targetOffset", function()
	it("slides along its lane, out to the swing on either side and back", function()
		expect(ParkRules.targetOffset(TARGET, 0)).toEqual(Vector3.new(4, 0, 2))
		local quarter = ParkRules.targetOffset(TARGET, 1)
		expect(quarter.X).toBe(4)
		expect(quarter.Z).toBeCloseTo(12, 4)
		expect(ParkRules.targetOffset(TARGET, 3).Z).toBeCloseTo(-8, 4)
		expect(ParkRules.targetOffset(TARGET, 4).Z).toBeCloseTo(2, 4)
	end)

	it("starts each target at its own place in the swing", function()
		local later = table.clone(TARGET)
		later.start = 0.25
		expect(ParkRules.targetOffset(later, 0).Z).toBeCloseTo(12, 4)
	end)

	it("never leaves its lane", function()
		for step = 0, 40 do
			local offset = ParkRules.targetOffset(TARGET, step * 0.37)
			expect(offset.X).toBe(4)
			expect(math.abs(offset.Z - 2) <= 10 + 1e-6).toBe(true)
		end
	end)
end)

describe("ParkRules.isUp", function()
	it("is up until punched, and up again once its time down is over", function()
		expect(ParkRules.isUp(nil, 5)).toBe(true)
		expect(ParkRules.isUp(6, 5)).toBe(false)
		expect(ParkRules.isUp(6, 6)).toBe(true)
	end)
end)

describe("ParkRules.tilt", function()
	local settings = table.clone(Config.park)
	settings.targetDownSeconds = 1

	it("stands up straight when never punched", function()
		expect(ParkRules.tilt(nil, 5, settings)).toBe(0)
	end)

	it("falls over at once, lies down, and pops back up when its time down is over", function()
		-- Punched at 10, so down until 11.
		expect(ParkRules.tilt(11, 9.9, settings)).toBe(0)
		local falling = ParkRules.tilt(11, 10.05, settings)
		expect(falling > 0 and falling < math.rad(80)).toBe(true)
		expect(ParkRules.tilt(11, 10.5, settings)).toBeCloseTo(math.rad(80), 4)
		local rising = ParkRules.tilt(11, 11.07, settings)
		expect(rising > 0 and rising < math.rad(80)).toBe(true)
		expect(ParkRules.tilt(11, 11.5, settings)).toBe(0)
	end)
end)

describe("ParkRules.secondsLeft", function()
	it("counts whole seconds up, and stops at 0", function()
		expect(ParkRules.secondsLeft(20, 0)).toBe(20)
		expect(ParkRules.secondsLeft(20, 0.5)).toBe(20)
		expect(ParkRules.secondsLeft(20, 19.2)).toBe(1)
		expect(ParkRules.secondsLeft(20, 25)).toBe(0)
	end)
end)

describe("ParkRules.spot", function()
	it("measures places from the middle of the park in the lobby", function()
		local lobby = table.clone(Config.lobby)
		lobby.center = Vector3.new(0, 20, 100)
		lobby.miniGameOffset = Vector3.new(10, 0, 0)
		expect(ParkRules.center(lobby)).toEqual(Vector3.new(10, 20, 100))
		expect(ParkRules.spot(lobby, Vector2.new(-3, 5))).toEqual(Vector3.new(7, 20, 105))
	end)
end)

describe("ParkRules.coinsFor", function()
	local settings = table.clone(Config.park)
	settings.pointsPerCoin = 3
	settings.coinsPerRound = 5

	it("pays a coin for every 3 points, at most 5 a round", function()
		local coins: { number } = {}
		for _, score in { 0, 2, 3, 8, 14, 15, 40 } do
			table.insert(coins, ParkRules.coinsFor(score, settings))
		end
		expect(coins).toEqual({ 0, 0, 1, 2, 4, 5, 5 })
	end)

	it("pays nothing for a broken score", function()
		expect(ParkRules.coinsFor(0 / 0, settings)).toBe(0)
		expect(ParkRules.coinsFor(-6, settings)).toBe(0)
	end)
end)
