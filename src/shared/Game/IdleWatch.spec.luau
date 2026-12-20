--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IdleWatch = require(script.Parent.IdleWatch)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SETTINGS = { matchesToAfk = 2, moveStuds = 6, settleSeconds = 2, checkSeconds = 1 }

local function idleMatch(watch: IdleWatch.IdleWatch, userIds: { number }): { number }
	watch.matchStarted(userIds)
	watch.fightStarted(0)
	for _, userId in userIds do
		watch.observe(userId, Vector3.zero, 3)
		watch.observe(userId, Vector3.new(1, 0, 0), 10)
	end
	return watch.matchEnded()
end

describe("IdleWatch", function()
	it("switches a player to AFK after doing nothing in two matches in a row", function()
		local watch = IdleWatch.new(SETTINGS)
		expect(idleMatch(watch, { 1 })).toEqual({})
		expect(idleMatch(watch, { 1 })).toEqual({ 1 })
	end)

	it("counts walking far enough as playing", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1 })
		watch.fightStarted(0)
		watch.observe(1, Vector3.zero, 3)
		watch.observe(1, Vector3.new(7, 0, 0), 4)
		expect(watch.matchEnded()).toEqual({})
		expect(idleMatch(watch, { 1 })).toEqual({})
	end)

	it("counts a punch as playing", function()
		local watch = IdleWatch.new(SETTINGS)
		idleMatch(watch, { 1 })
		watch.matchStarted({ 1 })
		watch.fightStarted(0)
		watch.punched(1)
		expect(watch.matchEnded()).toEqual({})
		expect(idleMatch(watch, { 1 })).toEqual({})
	end)

	it("does not count being moved before the fight has settled", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1 })
		watch.fightStarted(0)
		watch.observe(1, Vector3.zero, 0.5)
		watch.observe(1, Vector3.new(20, 0, 0), 1)
		watch.observe(1, Vector3.new(20, 0, 0), 3)
		expect(watch.matchEnded()).toEqual({})
		expect(idleMatch(watch, { 1 })).toEqual({ 1 })
	end)

	it("does not count a match that ended before the fight started", function()
		local watch = IdleWatch.new(SETTINGS)
		expect(idleMatch(watch, { 1 })).toEqual({})
		watch.matchStarted({ 1 })
		expect(watch.matchEnded()).toEqual({})
		expect(idleMatch(watch, { 1 })).toEqual({ 1 })
	end)

	it("forgets a player who left", function()
		local watch = IdleWatch.new(SETTINGS)
		idleMatch(watch, { 1 })
		watch.forget(1)
		expect(idleMatch(watch, { 1 })).toEqual({})
	end)

	it("says who took part, until the next match starts", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1, 2, 3 })
		watch.fightStarted(0)
		watch.punched(1)
		watch.observe(2, Vector3.zero, 3)
		watch.observe(2, Vector3.new(0, 0, 8), 5)
		watch.observe(3, Vector3.zero, 3)
		expect({ watch.tookPart(1), watch.tookPart(2), watch.tookPart(3), watch.tookPart(4) }).toEqual({
			true,
			true,
			false,
			false,
		})
		watch.matchEnded()
		-- The payout asks once the match is over.
		expect(watch.tookPart(1)).toBe(true)
		watch.matchStarted({ 1 })
		expect(watch.tookPart(1)).toBe(false)
	end)

	it("only counts punches thrown during the fight", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1 })
		watch.punched(1)
		expect(watch.tookPart(1)).toBe(false)
		watch.fightStarted(0)
		watch.matchEnded()
		watch.punched(1)
		expect(watch.tookPart(1)).toBe(false)
	end)

	it("does not count being thrown by a hit as walking", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1 })
		watch.fightStarted(0)
		watch.observe(1, Vector3.zero, 3)
		watch.pushed(1)
		-- Where the hit threw them is where the measuring starts again.
		watch.observe(1, Vector3.new(15, 0, 0), 5)
		expect(watch.tookPart(1)).toBe(false)
		watch.observe(1, Vector3.new(22, 0, 0), 7)
		expect(watch.tookPart(1)).toBe(true)
	end)

	it("does not count falling or jumping on the spot as walking", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1 })
		watch.fightStarted(0)
		watch.observe(1, Vector3.new(4, 23, 0), 3)
		-- Falling with a tile that dropped, then a jump: up and down only.
		watch.observe(1, Vector3.new(4, 14, 0), 4)
		watch.observe(1, Vector3.new(4, 30, 0), 5)
		expect(watch.tookPart(1)).toBe(false)
		watch.observe(1, Vector3.new(4, 23, 7), 6)
		expect(watch.tookPart(1)).toBe(true)
	end)

	it("still knows what a player who left did, but does not count the match for them", function()
		local watch = IdleWatch.new(SETTINGS)
		watch.matchStarted({ 1, 2 })
		watch.fightStarted(0)
		watch.punched(1)
		watch.forget(1)
		watch.forget(2)
		expect(watch.tookPart(1)).toBe(true)
		expect(watch.matchEnded()).toEqual({})
		-- Player 2 did nothing in that match but left: back again, they start counting from nothing.
		expect(idleMatch(watch, { 2 })).toEqual({})
	end)
end)
