--!strict

-- Tests that the platform always falls away completely, whatever goes wrong with one tile. (When each tile falls is
-- tested in TileSchedule.spec.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.Game.ArenaLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local TileFall = require(script.Parent.TileFall)

local afterEach = JestGlobals.afterEach
local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local WAITING, FIGHT, WINNER = { phase = "Waiting" } :: any, { phase = "Fight" } :: any, { phase = "Winner" } :: any

describe("TileFall", function()
	local settings = table.clone(Config.tiles)
	-- What happened to the stand-in arena: its tiles that still stand, which ones dropped or were taken away, which ones
	-- cannot drop, and how often the warnings were taken off.
	local standing: { [string]: boolean }
	local dropped: { string }
	local removed: { string }
	local broken: { [string]: boolean }
	local calmed: number
	local tileFall: TileFall.TileFall

	local function standingIds(): { string }
		local ids: { string } = {}
		for id in standing do
			table.insert(ids, id)
		end
		table.sort(ids)
		return ids
	end

	beforeEach(function()
		-- Everything falls at once, right at "GO!".
		Config.tiles.firstFallAt = 0
		Config.tiles.sectionEvery = 0
		Config.tiles.centreEvery = 0
		Config.tiles.warnSeconds = 0
		standing, dropped, removed, broken, calmed = {}, {}, {}, {}, 0
		for ring = 1, Config.arena.rings do
			for side = 1, ArenaLayout.SIDES do
				standing[ArenaLayout.tileId(ring, side)] = true
			end
		end
		tileFall = TileFall.new({
			tileIds = standingIds,
			warnTile = function() end,
			dropTile = function(id: string)
				if broken[id] then
					error("this tile is stuck")
				end
				standing[id] = nil
				table.insert(dropped, id)
			end,
			removeTile = function(id: string)
				standing[id] = nil
				table.insert(removed, id)
			end,
			calmTiles = function()
				calmed += 1
			end,
		} :: any)
	end)

	afterEach(function()
		tileFall.stop()
		for key, value in settings :: any do
			(Config.tiles :: any)[key] = value
		end
	end)

	it("drops every tile", function()
		tileFall.listener.onStateChanged(FIGHT, WAITING)
		expect(#dropped).toBe(Config.arena.rings * ArenaLayout.SIDES)
		expect(standingIds()).toEqual({})
		expect(removed).toEqual({})
	end)

	it("still drops every other tile when some fail, and takes those away at the end", function()
		broken = { R1S3 = true, R2S8 = true, R3S1 = true }
		tileFall.listener.onStateChanged(FIGHT, WAITING)
		expect(#dropped).toBe(Config.arena.rings * ArenaLayout.SIDES - 3)
		expect(removed).toEqual({ "R1S3", "R2S8", "R3S1" })
		expect(standingIds()).toEqual({})
	end)

	it("drops nothing more once the fight is over, and takes the warnings off", function()
		Config.tiles.firstFallAt = 0.05
		tileFall.listener.onStateChanged(FIGHT, WAITING)
		local before = calmed
		tileFall.listener.onStateChanged(WINNER, FIGHT)
		expect(calmed).toBe(before + 1)
		task.wait(0.15)
		expect(dropped).toEqual({})
		expect(#standingIds()).toBe(Config.arena.rings * ArenaLayout.SIDES)
	end)
end)
