--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local LaunchChecks = require(script.Parent.LaunchChecks)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local DAY = 24 * 60 * 60

-- The game's offers as if the owner had made every product on Roblox.
local function made(): Config.RobuxSettings
	local robux = table.clone(Config.robux)
	robux.coinBundles = {}
	for index, bundle in Config.robux.coinBundles do
		local copy = table.clone(bundle)
		copy.productId = 1000 + index
		table.insert(robux.coinBundles, copy)
	end
	robux.boost = table.clone(Config.robux.boost)
	robux.boost.productId = 2000
	robux.exclusives = {}
	for index, exclusive in Config.robux.exclusives do
		local copy = table.clone(exclusive)
		-- A pass may have the same id as a product: they are counted apart.
		copy.passId = 1000 + index
		table.insert(robux.exclusives, copy)
	end
	robux.premium = table.clone(Config.robux.premium)
	robux.premium.products = { 4001 }
	return robux
end

-- A game that goes live on the first day of season 1, with everything done.
local function ready(): LaunchChecks.Facts
	return { at = Seasons.startsAt(1) + DAY / 2, serverSize = 8, matchSize = 8, robux = made() }
end

-- The only thing left to do. Fails when there is more or less than one.
local function only(facts: LaunchChecks.Facts): string
	local list = LaunchChecks.toDo(facts)
	expect(#list).toBe(1)
	return list[1]
end

describe("LaunchChecks", function()
	it("has nothing to say about a game that is ready", function()
		expect(LaunchChecks.toDo(ready())).toEqual({})
	end)

	it("asks for the launch Monday when season 1 began long before the launch", function()
		local facts = ready()
		facts.at = Seasons.startsAt(1) + 6 * DAY
		expect(LaunchChecks.toDo(facts)).toEqual({})
		facts.at = Seasons.startsAt(1) + 9 * DAY
		expect(only(facts)).toMatch("Config.pass.firstSeason")
	end)

	it("says when the Battle Pass starts for a launch before season 1", function()
		local facts = ready()
		facts.at = Seasons.startsAt(1) - DAY
		expect(only(facts)).toMatch("^Go live on or after")
	end)

	it("asks for the next season's rewards two weeks before it starts, and complains when it runs without", function()
		local last = Seasons.count()
		local facts = ready()
		facts.robux.premium.products = {}
		for number = 1, last + 1 do
			facts.robux.premium.products[number] = 4000 + number
		end
		facts.at = Seasons.endsAt(last) - 10 * DAY
		local list = LaunchChecks.toDo(facts)
		expect(list[#list]).toMatch(`add season {last + 1}`)
		facts.at = Seasons.endsAt(last) + DAY
		expect(only(facts)).toMatch("without rewards")
	end)

	it("lists the Robux offers without an id in one line", function()
		local facts = ready()
		facts.robux.coinBundles[2].productId = 0
		facts.robux.premium.products = { 0 }
		facts.robux.exclusives[1].passId = 0
		local line = only(facts)
		expect(line).toMatch("^3 Robux offers have no id yet")
		expect(line).toMatch(facts.robux.coinBundles[2].id)
		expect(line).toMatch("premium_1")
		expect(line).toMatch(facts.robux.exclusives[1].item)

		-- The pass of a later season does not have to be for sale yet; this season's does.
		facts = ready()
		facts.robux.premium.products = { 4001, 0 }
		expect(LaunchChecks.toDo(facts)).toEqual({})
		facts.robux.premium.products = {}
		expect(only(facts)).toMatch("premium_1")
	end)

	it("notices an id that cannot be right, and one that is used twice", function()
		for _, id in { -5, 12.5, math.huge } do
			local facts = ready()
			facts.robux.boost.productId = id
			expect(only(facts)).toMatch("boost cannot be right")
		end
		local facts = ready()
		facts.robux.boost.productId = facts.robux.coinBundles[1].productId
		expect(only(facts)).toMatch("have the same id")
	end)

	it("warns when a server takes more players than a match", function()
		local facts = ready()
		facts.serverSize = 60
		expect(only(facts)).toMatch("^Set the server size on Roblox to 8 players")
		facts.serverSize = 6
		expect(LaunchChecks.toDo(facts)).toEqual({})
	end)
end)
