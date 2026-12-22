--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local WeeklyWins = require(script.Parent.WeeklyWins)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local WEEK = 2972

-- "week:wins", to compare a score in one go.
local function decoded(score: number): string
	local week, wins = WeeklyWins.decode(score)
	return `{week}:{wins}`
end

describe("WeeklyWins", function()
	it("keeps the week and the wins in one score", function()
		expect(WeeklyWins.encode(WEEK, 3)).toBe(297200003)
		expect(decoded(297200003)).toBe("2972:3")
		expect(decoded(WeeklyWins.encode(WEEK, 0))).toBe("2972:0")
	end)

	it("sorts more wins higher, and this week above earlier weeks", function()
		expect(WeeklyWins.encode(WEEK, 5) > WeeklyWins.encode(WEEK, 4)).toBe(true)
		expect(WeeklyWins.encode(WEEK, 1) > WeeklyWins.encode(WEEK - 1, 99)).toBe(true)
	end)

	it("counts a win on top of this week's wins", function()
		expect(decoded(WeeklyWins.afterWin(WeeklyWins.encode(WEEK, 4), WEEK))).toBe("2972:5")
	end)

	it("starts again from one win in a new week", function()
		expect(decoded(WeeklyWins.afterWin(WeeklyWins.encode(WEEK - 1, 30), WEEK))).toBe("2972:1")
	end)

	it("starts from one win for a player who never won, or a broken score", function()
		expect(decoded(WeeklyWins.afterWin(nil, WEEK))).toBe("2972:1")
		expect(decoded(WeeklyWins.afterWin("lots", WEEK))).toBe("2972:1")
		expect(decoded(WeeklyWins.afterWin(0 / 0, WEEK))).toBe("2972:1")
		expect(decoded(WeeklyWins.afterWin(-5, WEEK))).toBe("2972:1")
		expect(decoded(WeeklyWins.afterWin(math.huge, WEEK))).toBe("2972:1")
	end)

	it("adds several wins at once (wins that had to wait to be saved)", function()
		expect(decoded(WeeklyWins.afterWins(WeeklyWins.encode(WEEK, 4), WEEK, 3))).toBe("2972:7")
		expect(decoded(WeeklyWins.afterWins(nil, WEEK, 2))).toBe("2972:2")
		expect(decoded(WeeklyWins.afterWins(WeeklyWins.encode(WEEK - 1, 9), WEEK, 2))).toBe("2972:2")
	end)

	it("keeps counting in a later week from a server whose clock is ahead", function()
		expect(decoded(WeeklyWins.afterWin(WeeklyWins.encode(WEEK + 1, 1), WEEK))).toBe("2973:2")
	end)

	it("never lets the wins spill into the week", function()
		local full = WeeklyWins.encode(WEEK, WeeklyWins.PER_WEEK - 1)
		expect(decoded(WeeklyWins.afterWin(full, WEEK))).toBe("2972:99999")
		expect(decoded(WeeklyWins.encode(WEEK, 250000))).toBe("2972:99999")
	end)

	it("reads only the players with a win this week", function()
		local low, high = WeeklyWins.range(WEEK)
		expect(low).toBe(WeeklyWins.encode(WEEK, 1))
		expect(high).toBe(WeeklyWins.encode(WEEK, 99999))
		expect(WeeklyWins.encode(WEEK - 1, 99999) < low).toBe(true)
		expect(WeeklyWins.encode(WEEK + 1, 0) > high).toBe(true)
	end)

	it("turns the store's entries into rows, best first, skipping anything broken", function()
		local rows = WeeklyWins.rows({
			{ key = "111", value = WeeklyWins.encode(WEEK, 9) },
			{ key = "not a user", value = WeeklyWins.encode(WEEK, 8) },
			{ key = "222", value = WeeklyWins.encode(WEEK, 7) },
			{ key = "-3", value = WeeklyWins.encode(WEEK, 6) },
			{ key = "333", value = WeeklyWins.encode(WEEK - 1, 50) },
			{ key = "444", value = WeeklyWins.encode(WEEK, 0) },
		}, WEEK)
		expect(#rows).toBe(2)
		expect(rows[1].userId).toBe(111)
		expect(rows[1].wins).toBe(9)
		expect(rows[2].userId).toBe(222)
		expect(rows[2].wins).toBe(7)
	end)

	it("says how long until the new week", function()
		expect(WeeklyWins.resetText(2 * 86400 + 5 * 3600 + 59)).toBe("New week in 2d 5h")
		expect(WeeklyWins.resetText(86400)).toBe("New week in 1d 0h")
		expect(WeeklyWins.resetText(3 * 3600 + 7 * 60)).toBe("New week in 3h 7m")
		expect(WeeklyWins.resetText(12 * 60 + 30)).toBe("New week in 12m")
		expect(WeeklyWins.resetText(20)).toBe("New week in 1m")
		expect(WeeklyWins.resetText(-4)).toBe("New week in 1m")
		expect(WeeklyWins.resetText(0 / 0)).toBe("New week in 1m")
	end)
end)
