--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local SaveWait = require(script.Parent.SaveWait)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local TIMING: SaveWait.Timing = {
	pollSeconds = 0.25,
	firstRetrySeconds = 10,
	maxRetrySeconds = 60,
}

-- A pretend clock and data session: `savedAfter` is how many saves it takes until the save works (nil: never), and
-- the session ends at `endsAt` seconds.
local function pretend(savedAfter: number?, endsAt: number)
	local clock = 0
	local asks: { number } = {}
	local deps: SaveWait.Deps = {
		isActive = function(): boolean
			return clock < endsAt
		end,
		isSaved = function(): boolean
			return savedAfter ~= nil and #asks >= savedAfter
		end,
		save = function(): boolean
			table.insert(asks, clock)
			return true
		end,
		wait = function(seconds: number)
			clock += seconds
		end,
		now = function(): number
			return clock
		end,
	}
	return deps, asks
end

describe("SaveWait", function()
	it("is done as soon as the first save works", function()
		local deps, asks = pretend(1, 1000)
		expect(SaveWait.untilSaved(deps, TIMING)).toBe(true)
		expect(asks).toEqual({ 0 })
	end)

	it("asks again less and less often while saving keeps failing, and gives up when the session ends", function()
		local deps, asks = pretend(nil, 200)
		expect(SaveWait.untilSaved(deps, TIMING)).toBe(false)
		-- At once, then after 10, 20, 40 and 60 seconds, and every 60 seconds from then on.
		expect(asks).toEqual({ 0, 10, 30, 70, 130, 190 })
	end)

	it("is done once a later save works", function()
		local deps, asks = pretend(3, 1000)
		expect(SaveWait.untilSaved(deps, TIMING)).toBe(true)
		expect(asks).toEqual({ 0, 10, 30 })
	end)

	it("does not wait at all for a session that already ended", function()
		local deps, asks = pretend(1, 0)
		expect(SaveWait.untilSaved(deps, TIMING)).toBe(false)
		expect(#asks).toBe(0)
	end)

	it("asks again a moment later when it was too soon after another purchase's save", function()
		local clock = 0
		local asks: { number } = {}
		local saved = false
		local deps: SaveWait.Deps = {
			isActive = function(): boolean
				return true
			end,
			isSaved = function(): boolean
				return saved
			end,
			save = function(): boolean
				-- Another purchase asked for a save just before: allowed again from 7 seconds.
				if clock < 7 then
					return false
				end
				table.insert(asks, clock)
				saved = true
				return true
			end,
			wait = function(seconds: number)
				clock += seconds
			end,
			now = function(): number
				return clock
			end,
		}
		expect(SaveWait.untilSaved(deps, TIMING)).toBe(true)
		expect(asks).toEqual({ 7 })
	end)

	it("spaces out saves asked for by several purchases at once", function()
		local clock = 0
		local saves = 0
		local ask = SaveWait.spaced(
			function()
				saves += 1
			end,
			7,
			function(): number
				return clock
			end
		)
		expect(ask()).toBe(true)
		clock = 3
		expect(ask()).toBe(false)
		clock = 7
		expect(ask()).toBe(true)
		expect(saves).toBe(2)
	end)
end)
