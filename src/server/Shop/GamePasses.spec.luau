--!strict

-- Tests giving the exclusive cosmetics to the players who bought their game passes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GamePasses = require(script.Parent.GamePasses)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)

local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The exclusives as if the owner had made the Galaxy Glove's and the Rainbow Blast's game passes (11 and 12); the Mega
-- Punch pass is not made yet.
local function made(): Config.RobuxSettings
	local settings = table.clone(Config.robux)
	settings.exclusives = {
		{ item = "glove_galaxy", robux = 499, passId = 11 },
		{ item = "hit_rainbow", robux = 399, passId = 12 },
		{ item = "text_mega", robux = 249, passId = 0 },
	}
	return settings
end

describe("GamePasses", function()
	local player = { Name = "Tester", UserId = 7 } :: any
	local owned: { [string]: boolean }
	local asked: { number }
	local worn: { string }
	local fighting: boolean
	local deps: GamePasses.Deps

	beforeEach(function()
		owned = {}
		asked = {}
		worn = {}
		fighting = false
		local stand = {} :: any
		stand.grantExclusive = function(_player: Player, id: string): boolean?
			if owned[id] then
				return false
			end
			owned[id] = true
			return true
		end
		deps = {
			data = stand :: PlayerDataApi.PlayerData,
			wear = function(_player: Player, _category, id: string)
				table.insert(worn, id)
			end,
			inMatch = function(): boolean
				return fighting
			end,
			owns = function(_player: Player, passId: number): boolean
				table.insert(asked, passId)
				return passId == 12
			end,
			settings = made(),
		}
	end)

	it("gives a joining player the exclusives whose passes they own, without putting them on", function()
		expect(GamePasses.check(deps, player)).toEqual({ "hit_rainbow" })
		-- A pass that is not made yet is not asked about.
		expect(asked).toEqual({ 11, 12 })
		expect(owned.hit_rainbow).toBe(true)
		expect(worn).toEqual({})
		-- Next time nothing is new.
		expect(GamePasses.check(deps, player)).toEqual({})
	end)

	it("puts a cosmetic on the moment it is bought, except during a match", function()
		expect(GamePasses.bought(deps, player, "glove_galaxy")).toBe(true)
		expect(worn).toEqual({ "glove_galaxy" })
		fighting = true
		expect(GamePasses.bought(deps, player, "hit_rainbow")).toBe(true)
		expect(worn).toEqual({ "glove_galaxy" })
		expect(owned.hit_rainbow).toBe(true)
	end)

	it("gives a pass's cosmetic only once Roblox confirms it was bought, never for a free trial", function()
		-- Bought: Roblox says the Rainbow Blast's pass (12) is owned.
		expect(GamePasses.finished(deps, player, 12, true)).toBe("hit_rainbow")
		-- A free trial of the Galaxy Glove's pass (11): the prompt says "purchased", but Roblox says it is not owned.
		expect(GamePasses.finished(deps, player, 11, true)).toBe(nil)
		-- Closed without buying, and a pass that is not the game's: Roblox is not even asked.
		asked = {}
		expect(GamePasses.finished(deps, player, 12, false)).toBe(nil)
		expect(GamePasses.finished(deps, player, 99, true)).toBe(nil)
		expect(asked).toEqual({})
	end)
end)
