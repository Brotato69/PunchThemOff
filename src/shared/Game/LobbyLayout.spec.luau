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
	miniGameOffset = Vector3.new(15, 0, 0),
	miniGameSize = Vector2.new(20, 30),
	leaderboardOffset = Vector3.new(-24, 0, -6),
	respawnSeconds = 2,
	respawnRetrySeconds = { 1 },
}

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 1e-4
end

describe("LobbyLayout", function()
	it("has players appear on the floor, facing the arena", function()
		expect(near(LobbyLayout.spawnPoint(SETTINGS), Vector3.new(-10, 20, 110))).toBe(true)
		local spawn = LobbyLayout.spawnFrame(SETTINGS)
		expect(near(spawn.Position, Vector3.new(-10, 20, 110))).toBe(true)
		expect(near(spawn.LookVector, Vector3.new(0, 0, -1))).toBe(true)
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

	it("counts a body standing or jumping on the island as in the lobby, but not one in the water", function()
		expect(LobbyLayout.holds(SETTINGS, Vector3.new(0, 23, 100))).toBe(true)
		expect(LobbyLayout.holds(SETTINGS, Vector3.new(0, 33, 100))).toBe(true)
		expect(LobbyLayout.holds(SETTINGS, Vector3.new(0, 15, 100))).toBe(false)
		expect(LobbyLayout.holds(SETTINGS, Vector3.new(40, 23, 100))).toBe(false)
	end)

	it("knows whether something stands between the camera and the character", function()
		local sign, half = CFrame.new(0, 5, 0), Vector3.new(4, 3, 0.5)
		local crosses = LobbyLayout.crosses
		-- Straight through it, and past it on every side.
		expect(crosses(sign, half, Vector3.new(0, 5, 10), Vector3.new(0, 5, -10))).toBe(true)
		expect(crosses(sign, half, Vector3.new(6, 5, 10), Vector3.new(6, 5, -10))).toBe(false)
		expect(crosses(sign, half, Vector3.new(0, 9, 10), Vector3.new(0, 9, -10))).toBe(false)
		-- It stands behind the character, or behind the camera.
		expect(crosses(sign, half, Vector3.new(0, 5, 10), Vector3.new(0, 5, 2))).toBe(false)
		expect(crosses(sign, half, Vector3.new(0, 5, -2), Vector3.new(0, 5, -10))).toBe(false)
		-- At an angle, over its top edge.
		expect(crosses(sign, half, Vector3.new(0, 20, 10), Vector3.new(0, 5, -10))).toBe(false)
		expect(crosses(sign, half, Vector3.new(0, 9, 10), Vector3.new(0, 5, -10))).toBe(true)
		-- Turned a quarter, it only blocks what crosses its short side.
		local turned = sign * CFrame.Angles(0, math.rad(90), 0)
		expect(crosses(turned, half, Vector3.new(2, 5, 10), Vector3.new(2, 5, -10))).toBe(false)
		expect(crosses(turned, half, Vector3.new(0, 5, 10), Vector3.new(0, 5, -10))).toBe(true)
	end)
end)
