--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local WeeklyWins = require(script.Parent.WeeklyWins)
local WinsBoard = require(script.Parent.WinsBoard)
local WinsSaver = require(script.Parent.WinsSaver)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local WEEK = 2972
local PLAYER = 101

-- A store in memory whose saving can be switched off, as when Roblox's data service fails.
local function flakyStore()
	local store = WinsBoard.memoryStore()
	local state = { down = false }
	local function update(key: string, change: (stored: unknown) -> number): number?
		if state.down then
			return nil
		end
		return store.update(key, change)
	end
	return update, store, state
end

local function winsIn(store: WinsBoard.Store, week: number): number
	local low, high = WeeklyWins.range(week)
	local entries = store.top(10, low, high) or {}
	for _, row in WeeklyWins.rows(entries, week) do
		if row.userId == PLAYER then
			return row.wins
		end
	end
	return 0
end

describe("WinsSaver", function()
	it("saves a win at once when the store works", function()
		local update, store = flakyStore()
		local saver = WinsSaver.new(update)
		expect(saver.win(PLAYER, WEEK)).toBe(WeeklyWins.encode(WEEK, 1))
		expect(winsIn(store, WEEK)).toBe(1)
		expect((saver.kept(PLAYER))).toBe(0)
	end)

	it("keeps wins the store could not save, and saves them all with the next try", function()
		local update, store, state = flakyStore()
		local saver = WinsSaver.new(update)
		state.down = true
		expect(saver.win(PLAYER, WEEK)).toBeNil()
		expect(saver.win(PLAYER, WEEK)).toBeNil()
		expect((saver.kept(PLAYER))).toBe(2)
		saver.retry(WEEK)
		expect((saver.kept(PLAYER))).toBe(2)

		state.down = false
		saver.retry(WEEK)
		expect((saver.kept(PLAYER))).toBe(0)
		expect(winsIn(store, WEEK)).toBe(2)
	end)

	it("adds kept wins to the wins other servers saved meanwhile", function()
		local update, store, state = flakyStore()
		local saver = WinsSaver.new(update)
		store.update(tostring(PLAYER), function(): number
			return WeeklyWins.encode(WEEK, 3)
		end)
		state.down = true
		saver.win(PLAYER, WEEK)
		state.down = false
		-- The next win saves the kept one with it.
		saver.win(PLAYER, WEEK)
		expect(winsIn(store, WEEK)).toBe(5)
		expect((saver.kept(PLAYER))).toBe(0)
	end)

	it("gives up kept wins once their week is over", function()
		local update, store, state = flakyStore()
		local saver = WinsSaver.new(update)
		state.down = true
		saver.win(PLAYER, WEEK)
		state.down = false
		saver.retry(WEEK + 1)
		expect((saver.kept(PLAYER))).toBe(0)
		expect(winsIn(store, WEEK)).toBe(0)
		expect(winsIn(store, WEEK + 1)).toBe(0)
	end)

	it("lets a new week's win replace an old week's kept wins", function()
		local update, store, state = flakyStore()
		local saver = WinsSaver.new(update)
		state.down = true
		saver.win(PLAYER, WEEK)
		state.down = false
		saver.win(PLAYER, WEEK + 1)
		expect(winsIn(store, WEEK + 1)).toBe(1)
		expect((saver.kept(PLAYER))).toBe(0)
	end)
end)
