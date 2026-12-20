--!strict

local JestGlobals = require(game:GetService("ReplicatedStorage").DevPackages.JestGlobals)
local FriendBonusCore = require(script.Parent.FriendBonusCore)

local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local ANNA, BEN, CARL, DINA = 1, 2, 3, 4

describe("FriendBonusCore", function()
	local friendships: { [string]: boolean }
	local told: { string }
	local asked: number
	local core: FriendBonusCore.FriendBonusCore

	local function pair(a: number, b: number): string
		return `{math.min(a, b)}-{math.max(a, b)}`
	end

	local function befriend(a: number, b: number)
		friendships[pair(a, b)] = true
	end

	beforeEach(function()
		friendships = {}
		told = {}
		asked = 0
		core = FriendBonusCore.new({
			areFriends = function(a: number, b: number): boolean
				asked += 1
				return friendships[pair(a, b)] == true
			end,
			changed = function(userId: number, hasFriend: boolean)
				table.insert(told, `{userId}:{tostring(hasFriend)}`)
			end,
		})
	end)

	it("gives nobody the bonus while they are alone", function()
		core.join(ANNA)
		expect(core.hasFriend(ANNA)).toBe(false)
		expect(told).toEqual({})
	end)

	it("gives both friends the bonus when the second one joins", function()
		befriend(ANNA, BEN)
		core.join(ANNA)
		core.join(BEN)
		expect(core.hasFriend(ANNA)).toBe(true)
		expect(core.hasFriend(BEN)).toBe(true)
		expect(told).toEqual({ "2:true", "1:true" })
	end)

	it("gives nothing to players who are not friends", function()
		core.join(ANNA)
		core.join(BEN)
		expect(core.hasFriend(ANNA)).toBe(false)
		expect(core.hasFriend(BEN)).toBe(false)
	end)

	it("gives only the friends the bonus, not everyone in the server", function()
		befriend(ANNA, BEN)
		core.join(ANNA)
		core.join(BEN)
		core.join(CARL)
		expect(core.hasFriend(CARL)).toBe(false)
		expect(core.hasFriend(ANNA)).toBe(true)
	end)

	it("keeps the bonus at one level when more friends join, and says nothing new", function()
		befriend(ANNA, BEN)
		befriend(ANNA, CARL)
		befriend(BEN, CARL)
		core.join(ANNA)
		core.join(BEN)
		core.join(CARL)
		expect(core.hasFriend(CARL)).toBe(true)
		-- Anna was told once, even though two friends came after each other.
		local annaTold = 0
		for _, line in told do
			if line == "1:true" then
				annaTold += 1
			end
		end
		expect(annaTold).toBe(1)
	end)

	it("keeps the bonus until the last friend has left", function()
		befriend(ANNA, BEN)
		befriend(ANNA, CARL)
		core.join(ANNA)
		core.join(BEN)
		core.join(CARL)
		core.leave(BEN)
		expect(core.hasFriend(ANNA)).toBe(true)
		core.leave(CARL)
		expect(core.hasFriend(ANNA)).toBe(false)
		expect(told[#told]).toBe("1:false")
	end)

	it("gives the bonus again every time friends are together again, as often as it happens", function()
		befriend(ANNA, BEN)
		core.join(ANNA)
		for _ = 1, 3 do
			core.join(BEN)
			expect(core.hasFriend(ANNA)).toBe(true)
			core.leave(BEN)
			expect(core.hasFriend(ANNA)).toBe(false)
		end
	end)

	it("forgets a player who left", function()
		befriend(ANNA, BEN)
		core.join(ANNA)
		core.join(BEN)
		core.leave(BEN)
		expect(core.hasFriend(BEN)).toBe(false)
	end)

	it("asks about each pair once, and never about a player and themselves", function()
		core.join(ANNA)
		core.join(BEN)
		core.join(CARL)
		core.join(DINA)
		expect(asked).toBe(6)
		core.join(DINA)
		expect(asked).toBe(6)
	end)

	it("gives no bonus when a friend left while Roblox was still being asked", function()
		local leaving: FriendBonusCore.FriendBonusCore
		leaving = FriendBonusCore.new({
			areFriends = function(_: number, other: number): boolean
				-- The other player leaves while the answer is on its way. The answer is "friends".
				leaving.leave(other)
				return true
			end,
			changed = function() end,
		})
		leaving.join(ANNA)
		leaving.join(BEN)
		expect(leaving.hasFriend(ANNA)).toBe(false)
		expect(leaving.hasFriend(BEN)).toBe(false)
	end)

	it("gives no bonus to a player who left while Roblox was still being asked", function()
		local leaving: FriendBonusCore.FriendBonusCore
		leaving = FriendBonusCore.new({
			areFriends = function(userId: number, _: number): boolean
				leaving.leave(userId)
				return true
			end,
			changed = function() end,
		})
		leaving.join(ANNA)
		leaving.join(BEN)
		expect(leaving.hasFriend(ANNA)).toBe(false)
		expect(leaving.hasFriend(BEN)).toBe(false)
	end)
end)
