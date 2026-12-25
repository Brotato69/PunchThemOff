--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local TileSchedule = require(script.Parent.TileSchedule)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local TILES: Config.TileSettings = {
	firstFallAt = 25,
	sectionSize = 2,
	sectionEvery = 7.5,
	centreEvery = 4,
	warnSeconds = 3,
	fallSeconds = 1.2,
	stuckAfterSeconds = 15,
}

local function ringOf(id: string): number
	return tonumber(string.match(id, "^R(%d+)S")) :: number
end

local function sideOf(id: string): number
	return tonumber(string.match(id, "S(%d+)$")) :: number
end

local function build(seed: number): { TileSchedule.Step }
	return TileSchedule.build(3, TILES, Random.new(seed))
end

describe("TileSchedule", function()
	it("drops nothing in the opening, and the first section at 25 s", function()
		expect(build(1)[1].at).toBe(25)
	end)

	it("drops the outer ring from 25 to 55 s, in 4 sections of 2 neighbouring tiles, one every 7.5 s", function()
		for seed = 1, 20 do
			local steps = build(seed)
			local seen: { [string]: boolean } = {}
			for index = 1, 4 do
				local step = steps[index]
				expect(step.at).toBe(25 + (index - 1) * 7.5)
				expect(#step.tiles).toBe(2)
				local a, b = step.tiles[1], step.tiles[2]
				expect(ringOf(a)).toBe(1)
				expect(ringOf(b)).toBe(1)
				-- Neighbours, also across side 8 and side 1.
				expect(sideOf(b)).toBe(sideOf(a) % 8 + 1)
				seen[a], seen[b] = true, true
			end
			local count = 0
			for _ in seen do
				count += 1
			end
			expect(count).toBe(8)
		end
	end)

	it("drops the middle ring the same way from 55 s", function()
		local steps = build(7)
		for index = 5, 8 do
			expect(steps[index].at).toBe(55 + (index - 5) * 7.5)
			expect(#steps[index].tiles).toBe(2)
			for _, id in steps[index].tiles do
				expect(ringOf(id)).toBe(2)
			end
		end
	end)

	it("then drops the centre pieces one at a time, 4 s apart, until none are left", function()
		local steps = build(3)
		expect(#steps).toBe(16)
		for index = 9, 16 do
			expect(steps[index].at).toBe(85 + (index - 9) * 4)
			expect(#steps[index].tiles).toBe(1)
			expect(ringOf(steps[index].tiles[1])).toBe(3)
		end
		expect(steps[16].at).toBe(113)
	end)

	it("drops every tile exactly once", function()
		local seen: { [string]: number } = {}
		for _, step in build(11) do
			for _, id in step.tiles do
				seen[id] = (seen[id] or 0) + 1
			end
		end
		local count = 0
		for _, times in seen do
			expect(times).toBe(1)
			count += 1
		end
		expect(count).toBe(24)
	end)

	it("is random each match, so there is no safe spot to learn", function()
		local orders: { [string]: boolean } = {}
		for seed = 1, 10 do
			local first = build(seed)[1].tiles
			orders[`{first[1]},{first[2]}`] = true
		end
		local different = 0
		for _ in orders do
			different += 1
		end
		expect(different > 1).toBe(true)
	end)

	it("warns about every section 3 s before it drops", function()
		local events = TileSchedule.events(build(5), 3)
		expect(#events).toBe(32)
		expect(events[1].kind).toBe("Warn")
		expect(events[1].at).toBe(22)
		expect(events[1].dropsAt).toBe(25)
		expect(events[2].kind).toBe("Drop")
		expect(events[2].at).toBe(25)
		expect(events[2].tiles).toBe(events[1].tiles)
		for index = 2, #events do
			expect(events[index].at >= events[index - 1].at).toBe(true)
		end
	end)

	it("keeps warnings in order when they overlap the drop before", function()
		local quick: Config.TileSettings = table.clone(TILES)
		quick.centreEvery = 2
		local events = TileSchedule.events(TileSchedule.build(3, quick, Random.new(1)), 3)
		for index = 2, #events do
			local before, now = events[index - 1], events[index]
			expect(now.at >= before.at).toBe(true)
			if now.at == before.at then
				-- At the same moment, the drop comes first.
				expect(before.kind == "Drop" or now.kind == "Warn").toBe(true)
			end
		end
		-- Every drop is warned about first.
		local warnedAt: { [string]: number } = {}
		for _, event in events do
			for _, id in event.tiles do
				if event.kind == "Warn" then
					warnedAt[id] = event.at
				else
					expect(warnedAt[id]).toBe(event.at - 3)
				end
			end
		end
	end)

	it("pairs the tiles from either starting side", function()
		local pairings: { [string]: boolean } = {}
		for seed = 1, 30 do
			for index = 1, 4 do
				local section = build(seed)[index].tiles
				if section[1] == "R1S1" or section[2] == "R1S1" then
					pairings[`{section[1]},{section[2]}`] = true
				end
			end
		end
		-- Side 1 falls sometimes with side 2, sometimes with side 8.
		expect(pairings["R1S1,R1S2"]).toBe(true)
		expect(pairings["R1S8,R1S1"]).toBe(true)
	end)
end)
