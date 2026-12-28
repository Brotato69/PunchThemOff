--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ParkRules = require(script.Parent.ParkRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("ParkRules.holes", function()
	it("puts the holes in rows, evenly around the middle of the field", function()
		local settings = table.clone(Config.park)
		settings.columns = 2
		settings.rows = 3
		settings.spacing = Vector2.new(6, 5)
		expect(ParkRules.holes(settings)).toEqual({
			Vector2.new(-3, -5),
			Vector2.new(-3, 0),
			Vector2.new(-3, 5),
			Vector2.new(3, -5),
			Vector2.new(3, 0),
			Vector2.new(3, 5),
		})
	end)

	it("gives the game 24 holes", function()
		expect(#ParkRules.holes(Config.park)).toBe(24)
	end)
end)

describe("ParkRules.isUp", function()
	it("is up until its time is over, and not at all while it is down", function()
		expect(ParkRules.isUp(6, 5)).toBe(true)
		expect(ParkRules.isUp(6, 6)).toBe(false)
		expect(ParkRules.isUp(0, 5)).toBe(false)
	end)
end)

describe("ParkRules.move", function()
	it("comes up and goes down within a fraction of a second, and stays there", function()
		local halfway = ParkRules.move(0, true, 0.08)
		expect(halfway > 0 and halfway < 1).toBe(true)
		expect(ParkRules.move(halfway, true, 0.2)).toBe(1)
		expect(ParkRules.move(1, true, 5)).toBe(1)
		local sinking = ParkRules.move(1, false, 0.05)
		expect(sinking > 0 and sinking < 1).toBe(true)
		expect(ParkRules.move(sinking, false, 0.2)).toBe(0)
		expect(ParkRules.move(0, false, 5)).toBe(0)
	end)
end)

describe("ParkRules.drop", function()
	it("draws a pop in its place when it is up, and out of sight when it is down", function()
		expect(ParkRules.drop(1)).toBe(0)
		expect(ParkRules.drop(0)).toBe(ParkRules.DEPTH)
		-- It shoots up fast at first: halfway in time it is already most of the way up.
		expect(ParkRules.drop(0.5) < ParkRules.DEPTH / 2).toBe(true)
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
	it("measures places from the middle of the field in the lobby", function()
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
