--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local WeeklyWins = require(script.Parent.WeeklyWins)
local WinsBoard = require(script.Parent.WinsBoard)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local WEEK = 2972

-- Counts `wins` wins for the player with this key, as the board does after every match they win.
local function win(store: WinsBoard.Store, key: string, wins: number, week: number)
	for _ = 1, wins do
		store.update(key, function(stored: unknown): number
			return WeeklyWins.afterWin(stored, week)
		end)
	end
end

-- The board's rows as "user:wins" text, best first.
local function board(store: WinsBoard.Store, count: number): { string }
	local low, high = WeeklyWins.range(WEEK)
	local rows = WeeklyWins.rows(store.top(count, low, high) or {}, WEEK)
	local shown: { string } = {}
	for _, row in rows do
		table.insert(shown, `{row.userId}:{row.wins}`)
	end
	return shown
end

describe("WinsBoard's memory store (Studio)", function()
	it("lists this week's winners, most wins first, up to the board's size", function()
		local store = WinsBoard.memoryStore()
		win(store, "111", 2, WEEK)
		win(store, "222", 5, WEEK)
		win(store, "333", 1, WEEK)
		win(store, "444", 3, WEEK)
		expect(board(store, 3)).toEqual({ "222:5", "444:3", "111:2" })
	end)

	it("leaves last week's winners off this week's board", function()
		local store = WinsBoard.memoryStore()
		win(store, "111", 9, WEEK - 1)
		win(store, "222", 1, WEEK)
		expect(board(store, 10)).toEqual({ "222:1" })
	end)

	it("starts a player who won last week again from their first win this week", function()
		local store = WinsBoard.memoryStore()
		win(store, "111", 9, WEEK - 1)
		win(store, "111", 1, WEEK)
		expect(board(store, 10)).toEqual({ "111:1" })
	end)

	it("shows nobody before the first win", function()
		expect(board(WinsBoard.memoryStore(), 10)).toEqual({})
	end)
end)
