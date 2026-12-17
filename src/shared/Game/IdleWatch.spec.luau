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
end)
