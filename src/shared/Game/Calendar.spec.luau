--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Calendar = require(script.Parent.Calendar)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Sunday 20 December 2026, one second before midnight UTC, and Monday 21 December 2026 at midnight UTC.
local SUNDAY_LATE = 1797811199
local MONDAY_MIDNIGHT = 1797811200

describe("Calendar", function()
	it("starts a new day at midnight UTC", function()
		expect(Calendar.dayOf(0)).toBe(0)
		expect(Calendar.dayOf(86399)).toBe(0)
		expect(Calendar.dayOf(86400)).toBe(1)
		expect(Calendar.dayOf(SUNDAY_LATE)).toBe(20807)
		expect(Calendar.dayOf(MONDAY_MIDNIGHT)).toBe(20808)
	end)

	it("starts a new week on Monday at midnight UTC", function()
		expect(Calendar.weekOf(SUNDAY_LATE)).toBe(2971)
		expect(Calendar.weekOf(MONDAY_MIDNIGHT)).toBe(2972)
		-- The whole week until the next Sunday night is the same week.
		expect(Calendar.weekOf(MONDAY_MIDNIGHT + 7 * 86400 - 1)).toBe(2972)
		expect(Calendar.weekOf(MONDAY_MIDNIGHT + 7 * 86400)).toBe(2973)
	end)

	it("counts weeks from the first Monday of 1970", function()
		expect(Calendar.weekOf(4 * 86400)).toBe(0)
		expect(Calendar.weekOf(4 * 86400 - 1)).toBe(-1)
	end)

	it("knows when each week starts", function()
		expect(Calendar.weekStartsAt(2972)).toBe(MONDAY_MIDNIGHT)
		expect(Calendar.weekStartsAt(Calendar.weekOf(SUNDAY_LATE) + 1)).toBe(MONDAY_MIDNIGHT)
		expect(Calendar.weekStartsAt(0)).toBe(4 * 86400)
		expect(Calendar.weekOf(Calendar.weekStartsAt(2973))).toBe(2973)
	end)
end)
