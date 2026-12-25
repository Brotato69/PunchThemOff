--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LobbyLayout = require(script.Parent.LobbyLayout)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SETTINGS: Config.LobbySettings = {
	center = Vector3.new(0, 20, 100),
	size = Vector2.new(60, 40),
	spawnOffset = Vector3.new(-10, 0, 10),
	dummyOffset = Vector3.new(-10, 0, -4),
	miniGameOffset = Vector3.new(15, 0, 0),
	miniGameSize = Vector2.new(20, 30),
	leaderboardOffset = Vector3.new(-24, 0, -6),
	respawnSeconds = 2,
	respawnRetrySeconds = { 1 },
	dummyRespawnSeconds = 2,
}

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 1e-4
end

describe("LobbyLayout", function()
	it("puts players and the dummy on the floor, at their offsets from the middle", function()
		expect(near(LobbyLayout.spawnPoint(SETTINGS), Vector3.new(-10, 20, 110))).toBe(true)
		expect(near(LobbyLayout.dummyPoint(SETTINGS), Vector3.new(-10, 20, 96))).toBe(true)
	end)

	it("has players appear facing the dummy, and the dummy facing them", function()
		local spawn = LobbyLayout.spawnFrame(SETTINGS)
		expect(near(spawn.Position, Vector3.new(-10, 20, 110))).toBe(true)
		expect(near(spawn.LookVector, Vector3.new(0, 0, -1))).toBe(true)
		local dummy = LobbyLayout.dummyFrame(SETTINGS)
		expect(near(dummy.LookVector, Vector3.new(0, 0, 1))).toBe(true)
	end)

	it("knows what is over the floor", function()
		expect(LobbyLayout.isOverFloor(SETTINGS, Vector3.new(0, 50, 100))).toBe(true)
		expect(LobbyLayout.isOverFloor(SETTINGS, Vector3.new(29, 0, 119))).toBe(true)
		expect(LobbyLayout.isOverFloor(SETTINGS, Vector3.new(31, 20, 100))).toBe(false)
		expect(LobbyLayout.isOverFloor(SETTINGS, Vector3.new(0, 20, 79))).toBe(false)
	end)

	it("counts feet on the floor, or just above it, as standing on it", function()
		expect(LobbyLayout.isStandingOn(SETTINGS, Vector3.new(0, 20, 100))).toBe(true)
		expect(LobbyLayout.isStandingOn(SETTINGS, Vector3.new(0, 22.5, 100))).toBe(true)
		expect(LobbyLayout.isStandingOn(SETTINGS, Vector3.new(0, 30, 100))).toBe(false)
		expect(LobbyLayout.isStandingOn(SETTINGS, Vector3.new(0, 20, 50))).toBe(false)
	end)
end)
