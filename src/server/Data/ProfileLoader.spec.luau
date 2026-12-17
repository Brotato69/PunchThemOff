--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ProfileLoader = require(script.Parent.ProfileLoader)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

type Profile = { name: string }

-- A loader set-up where each piece is a stand-in the test controls.
local function options(overrides: { [string]: any }): ProfileLoader.Options<Profile>
	local base = {
		who = "Tester",
		start = function(): Profile?
			return { name = "profile" }
		end,
		prepare = function(_: Profile) end,
		release = function(_: Profile) end,
		stillHere = function(): boolean
			return true
		end,
		attempts = 3,
		retrySeconds = 1,
		wait = function(_: number): number
			return 0
		end,
	}
	for key, value in overrides do
		(base :: any)[key] = value
	end
	return base :: ProfileLoader.Options<Profile>
end

describe("ProfileLoader.load", function()
	it("gives the data, made ready, when all goes well", function()
		local prepared = 0
		local profile = ProfileLoader.load(options({
			prepare = function(_: Profile)
				prepared += 1
			end,
		}))
		expect(profile).toEqual({ name = "profile" })
		expect(prepared).toBe(1)
	end)

	it("tries again when starting throws an error, and gives the data once it works", function()
		local tries = 0
		local profile = ProfileLoader.load(options({
			start = function(): Profile?
				tries += 1
				if tries < 3 then
					error("already loaded in this session")
				end
				return { name = "late" }
			end,
		}))
		expect(tries).toBe(3)
		expect(profile).toEqual({ name = "late" })
	end)

	it("gives up with nothing, and does not throw, when every try throws", function()
		local tries = 0
		local profile = ProfileLoader.load(options({
			start = function(): Profile?
				tries += 1
				error("the data service is down")
			end,
		}))
		expect(tries).toBe(3)
		expect(profile).toBe(nil)
	end)

	it("waits between tries, but not after the last one", function()
		local waits: { number } = {}
		ProfileLoader.load(options({
			retrySeconds = 2,
			start = function(): Profile?
				error("down")
			end,
			wait = function(seconds: number): number
				table.insert(waits, seconds)
				return 0
			end,
		}))
		expect(waits).toEqual({ 2, 2 })
	end)

	it("does not try again after a plain no (another server holds the data, or the server is closing)", function()
		local tries = 0
		local profile = ProfileLoader.load(options({
			start = function(): Profile?
				tries += 1
				return nil
			end,
		}))
		expect(tries).toBe(1)
		expect(profile).toBe(nil)
	end)

	it("stops at once for a player who has left", function()
		local tries = 0
		local profile = ProfileLoader.load(options({
			stillHere = function(): boolean
				return false
			end,
			start = function(): Profile?
				tries += 1
				return { name = "x" }
			end,
		}))
		expect(tries).toBe(0)
		expect(profile).toBe(nil)
	end)

	it("stops trying once the player has left in the middle of the tries", function()
		local tries = 0
		local profile = ProfileLoader.load(options({
			stillHere = function(): boolean
				return tries < 1
			end,
			start = function(): Profile?
				tries += 1
				error("down")
			end,
		}))
		expect(tries).toBe(1)
		expect(profile).toBe(nil)
	end)

	it("does not use data that cannot be made ready, and lets go of it", function()
		local released: { Profile } = {}
		local profile = ProfileLoader.load(options({
			prepare = function(_: Profile)
				error("the save is broken beyond repair")
			end,
			release = function(loaded: Profile)
				table.insert(released, loaded)
			end,
		}))
		expect(profile).toBe(nil)
		expect(#released).toBe(1)
	end)

	it("still gives nothing when letting go also fails", function()
		local profile = ProfileLoader.load(options({
			prepare = function(_: Profile)
				error("broken")
			end,
			release = function(_: Profile)
				error("cannot even let go")
			end,
		}))
		expect(profile).toBe(nil)
	end)
end)
