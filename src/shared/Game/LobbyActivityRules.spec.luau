--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LobbyActivityRules = require(script.Parent.LobbyActivityRules)
local LobbyLayout = require(script.Parent.LobbyLayout)
local ParkRules = require(script.Parent.ParkRules)
local PlayerProfile = require(script.Parent.PlayerProfile)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Half the width of the wooden rim around a hole, in studs.
local HOLE_RADIUS = 2.5

describe("The lobby's layout", function()
	it("keeps the original island, and gives Punch-a-Pop precisely its left half", function()
		local lobby = Config.lobby
		expect(lobby.size).toEqual(Vector2.new(64, 44))
		expect(lobby.center).toEqual(Vector3.new(0, 20, 130))
		expect(lobby.miniGameSize).toEqual(Vector2.new(32, 44))
		expect(lobby.miniGameOffset).toEqual(Vector3.new(-16, 0, 0))
		expect(LobbyActivityRules.inPopArea(lobby.center + Vector3.new(-31, 3, 21))).toBe(true)
		expect(LobbyActivityRules.inPopArea(lobby.center + Vector3.new(1, 3, 0))).toBe(false)
		expect(LobbyActivityRules.inPopArea(lobby.center + Vector3.new(-33, 3, 0))).toBe(false)
	end)

	it("only counts players in the field, not on the spawn or below the island", function()
		local middle = ParkRules.center(Config.lobby)
		expect(LobbyActivityRules.inPopArea(middle + Vector3.yAxis * 3)).toBe(true)
		expect(LobbyActivityRules.inPopArea(LobbyLayout.spawnPoint(Config.lobby) + Vector3.yAxis * 3)).toBe(false)
		expect(LobbyActivityRules.inPopArea(middle - Vector3.yAxis * 5)).toBe(false)
	end)

	it("fits every hole inside the field, without overlapping", function()
		local half = Config.lobby.miniGameSize / 2
		local holes = ParkRules.holes(Config.park)
		for index, hole in holes do
			expect(math.abs(hole.X) + HOLE_RADIUS <= half.X).toBe(true)
			expect(math.abs(hole.Y) + HOLE_RADIUS <= half.Y).toBe(true)
			for other = index + 1, #holes do
				expect((hole - holes[other]).Magnitude >= HOLE_RADIUS * 2).toBe(true)
			end
		end
	end)

	it("keeps the tutorial and the hopping dummies on the right, outside the field", function()
		local lobby = Config.lobby
		local settings = Config.lobbyActivities
		for slot = 1, settings.tutorialSlots do
			local player, dummy = LobbyActivityRules.tutorialFrames(slot)
			for _, frame in { player, dummy } do
				expect(LobbyLayout.isOverFloor(lobby, frame.Position)).toBe(true)
				expect(LobbyActivityRules.inPopArea(frame.Position)).toBe(false)
			end
		end
		local center, half = settings.roamingCenter, settings.roamingHalfSize
		for _, x in { center.X - half.X, center.X + half.X } do
			for _, z in { center.Y - half.Y, center.Y + half.Y } do
				local position = lobby.center + Vector3.new(x, 0, z)
				expect(LobbyLayout.isOverFloor(lobby, position)).toBe(true)
				expect(LobbyActivityRules.inPopArea(position)).toBe(false)
			end
		end
	end)

	it("puts each tutorial dummy six studs in front of its player, with the water behind it", function()
		local first, dummy = LobbyActivityRules.tutorialFrames(1)
		local second = LobbyActivityRules.tutorialFrames(2)
		expect((dummy.Position - first.Position).Magnitude).toBe(6)
		expect(first.LookVector:Dot(Vector3.xAxis)).toBeCloseTo(1, 5)
		expect(dummy.LookVector:Dot(Vector3.xAxis)).toBeCloseTo(-1, 5)
		expect((second.Position - first.Position).Magnitude).toBe(5)
		local behind = dummy.Position + first.LookVector * 4
		expect(LobbyLayout.isOverFloor(Config.lobby, behind)).toBe(false)
	end)

	it("knows the view of a new player at their training dummy", function()
		local player, dummy = LobbyActivityRules.tutorialFrames(5)
		local at = player.Position
		local turned = player.Rotation * CFrame.Angles(0, math.rad(LobbyActivityRules.TUTORIAL_TURN), 0)
		-- Where the camera hangs, and what is between it and the player.
		expect(LobbyActivityRules.inTutorialView(at, at - turned.LookVector * 12)).toBe(true)
		expect(LobbyActivityRules.inTutorialView(at, at - turned.LookVector * 6 + Vector3.yAxis * 4)).toBe(true)
		-- Not their own dummy, nor what is far beside or behind them.
		expect(LobbyActivityRules.inTutorialView(at, dummy.Position)).toBe(false)
		expect(LobbyActivityRules.inTutorialView(at, at - turned.LookVector * 12 + turned.RightVector * 7)).toBe(false)
		expect(LobbyActivityRules.inTutorialView(at, at - turned.LookVector * 25)).toBe(false)
	end)

	it("leaves the hopping dummies room outside the view of one new player, at every tutorial place", function()
		local settings = Config.lobbyActivities
		local middle, half = settings.roamingCenter, settings.roamingHalfSize
		for place = 1, settings.tutorialSlots do
			local player = LobbyActivityRules.tutorialFrames(place)
			local free, all = 0, 0
			for x = middle.X - half.X, middle.X + half.X do
				for z = middle.Y - half.Y, middle.Y + half.Y do
					all += 1
					if
						not LobbyActivityRules.inTutorialView(
							player.Position,
							Config.lobby.center + Vector3.new(x, 0, z)
						)
					then
						free += 1
					end
				end
			end
			expect(free / all > 0.4).toBe(true)
		end
	end)
end)

describe("LobbyActivityRules.leavesRoom", function()
	local from, to = Vector3.new(0, 20, 0), Vector3.new(10, 20, 0)

	-- Whether a dummy that hops from `from` to `to` leaves one that stands still on this spot its room.
	local function pastOneStanding(x: number, y: number, z: number): boolean
		local there = Vector3.new(x, y, z)
		return LobbyActivityRules.leavesRoom(from, to, there, there)
	end

	it("keeps a dummy from hopping onto another one, or past it too closely", function()
		expect(pastOneStanding(10, 20, 0)).toBe(false)
		expect(pastOneStanding(5, 20, 2)).toBe(false)
		expect(pastOneStanding(12, 20, 0)).toBe(false)
	end)

	it("lets it hop where the others are out of the way, whatever their height", function()
		expect(pastOneStanding(5, 20, 4)).toBe(true)
		expect(pastOneStanding(14, 20, 0)).toBe(true)
		expect(pastOneStanding(5, 26, 1)).toBe(false)
	end)

	it("looks at the whole way of one that is hopping too, and not only at where it goes", function()
		-- Right across its path, although that one starts and ends far away.
		expect(LobbyActivityRules.leavesRoom(from, to, Vector3.new(5, 20, -8), Vector3.new(5, 20, 8))).toBe(false)
		-- Past the end of its path, and straight at it.
		expect(LobbyActivityRules.leavesRoom(from, to, Vector3.new(12, 20, -8), Vector3.new(12, 20, 8))).toBe(false)
		expect(LobbyActivityRules.leavesRoom(from, to, Vector3.new(20, 20, 0), Vector3.new(4, 20, 2))).toBe(false)
		-- Side by side, with room between them.
		expect(LobbyActivityRules.leavesRoom(from, to, Vector3.new(0, 20, 4), Vector3.new(10, 20, 4))).toBe(true)
		expect(LobbyActivityRules.leavesRoom(from, to, Vector3.new(14, 20, -8), Vector3.new(14, 20, 8))).toBe(true)
	end)

	it("lets a dummy that somebody punched onto another one go away from it, and not through it", function()
		local near = Vector3.new(-1, 20, 0)
		expect(LobbyActivityRules.leavesRoom(from, to, near, near)).toBe(true)
		expect(LobbyActivityRules.leavesRoom(from, -to, near, near)).toBe(false)
		-- Exactly on top of each other: any way out is fine.
		expect(LobbyActivityRules.leavesRoom(from, to, from, from)).toBe(true)
		-- On the path of one that comes along: out of its way.
		local comes, goes = Vector3.new(0, 20, -9), Vector3.new(0, 20, 9)
		expect(LobbyActivityRules.leavesRoom(from, to, comes, goes)).toBe(true)
	end)

	it("gives a dummy that appears the same room", function()
		expect(LobbyActivityRules.leavesRoom(nil, to, to + Vector3.zAxis * 4, to + Vector3.zAxis * 4)).toBe(true)
		expect(LobbyActivityRules.leavesRoom(nil, to, to + Vector3.zAxis, to + Vector3.zAxis)).toBe(false)
		expect(LobbyActivityRules.leavesRoom(nil, to, to - Vector3.zAxis * 8, to + Vector3.zAxis * 8)).toBe(false)
	end)
end)

describe("LobbyActivityRules.mayPunch", function()
	it("lets a player punch their own training dummy and every hopping dummy, and nobody else's dummy", function()
		expect(LobbyActivityRules.mayPunch(12, LobbyActivityRules.trainingDummyId(12))).toBe(true)
		expect(LobbyActivityRules.mayPunch(12, LobbyActivityRules.trainingDummyId(123))).toBe(false)
		expect(LobbyActivityRules.mayPunch(12, LobbyActivityRules.hoppingDummyId(1))).toBe(true)
		expect(LobbyActivityRules.mayPunch(12, LobbyActivityRules.hoppingDummyId(5))).toBe(true)
		-- Another player, or a test fighter.
		expect(LobbyActivityRules.mayPunch(12, "34")).toBe(false)
		expect(LobbyActivityRules.mayPunch(12, "-1001")).toBe(false)
	end)
end)

describe("LobbyActivityRules.tutorialPlace", function()
	it("starts in the middle of the waterfront and fills up toward both ends", function()
		local taken: { [number]: boolean } = {}
		local order: { number } = {}
		for _ = 1, Config.lobbyActivities.tutorialSlots do
			local place = LobbyActivityRules.tutorialPlace(function(candidate: number): boolean
				return not taken[candidate]
			end)
			assert(place ~= nil, "a free place is found")
			taken[place] = true
			table.insert(order, place)
		end
		expect(order).toEqual({ 5, 4, 6, 3, 7, 2, 8, 1 })
	end)

	it("has no place when all of them are taken", function()
		expect(LobbyActivityRules.tutorialPlace(function(): boolean
			return false
		end)).toBeNil()
	end)
end)

describe("LobbyActivityRules.nextRoundComing", function()
	local inField = ParkRules.center(Config.lobby) + Vector3.yAxis * 3
	local pause = Config.lobbyActivities.popRestartSeconds

	it("holds for the pause after a round, a moment longer than the server takes", function()
		expect(LobbyActivityRules.nextRoundComing(inField, 0)).toBe(true)
		expect(LobbyActivityRules.nextRoundComing(inField, pause)).toBe(true)
		-- No next round came (the player scored nothing and stands still).
		expect(LobbyActivityRules.nextRoundComing(inField, pause + 1)).toBe(false)
	end)

	it("ends as soon as the player leaves the field", function()
		local outside = LobbyLayout.spawnPoint(Config.lobby) + Vector3.yAxis * 3
		expect(LobbyActivityRules.nextRoundComing(outside, 0)).toBe(false)
	end)
end)

describe("LobbyActivityRules.popCount", function()
	it("brings up more pops for more players, up to all of them", function()
		expect(LobbyActivityRules.popCount(0, 24)).toBe(0)
		expect(LobbyActivityRules.popCount(1, 24)).toBe(5)
		expect(LobbyActivityRules.popCount(3, 24)).toBe(9)
		expect(LobbyActivityRules.popCount(20, 24)).toBe(24)
	end)
end)

describe("LobbyActivityRules.dummyReward", function()
	it("pays for a normal dummy only the last to hit it, and only soon after the hit", function()
		expect(LobbyActivityRules.dummyReward(false, 1, { [1] = 100, [2] = 99 }, 101)).toEqual({ [1] = 2 })
		expect(LobbyActivityRules.dummyReward(false, 1, { [1] = 100 }, 110)).toEqual({})
	end)

	it("pays for the golden dummy everyone who hit it lately, and the last one more", function()
		expect(LobbyActivityRules.dummyReward(true, 1, { [1] = 100, [2] = 82, [3] = 60 }, 101)).toEqual({
			[1] = 25,
			[2] = 10,
		})
		expect(LobbyActivityRules.dummyReward(true, 1, { [1] = 100, [2] = 100 }, 110)).toEqual({})
	end)
end)

describe("The lobby's daily coin limit", function()
	it("counts everything repeatable in the lobby together, but not the tutorial", function()
		local data = PlayerProfile.new()
		local cap = Config.park.coinsPerDay
		expect(cap).toBe(75)
		local function pay(coins: number, day: number): (number, boolean)
			return PlayerProfile.payPark(data, coins, day, cap)
		end
		local first = pay(70, 20807)
		expect(first).toBe(70)
		local second, capped = pay(25, 20807)
		expect(second).toBe(5)
		expect(capped).toBe(true)
		local third = pay(5, 20807)
		expect(third).toBe(0)
		expect(PlayerProfile.finishTutorial(data)).toBe(true)
		expect(data.coins).toBe(75 + 25)
		-- The next day starts again.
		local tomorrow = pay(5, 20808)
		expect(tomorrow).toBe(5)
	end)
end)
