--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Calendar = require(script.Parent.Calendar)
local Catalogue = require(script.Parent.Catalogue)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Seasons = require(script.Parent.Seasons)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function utc(year: number, month: number, day: number, hour: number?, minute: number?): number
	return DateTime.fromUniversalTime(year, month, day, hour or 0, minute or 0).UnixTimestamp
end

-- The tiers a track has items on, lowest first, and the items' rarities by tier.
local function tiersOf(items: { [number]: string }): ({ number }, { [number]: Catalogue.Rarity })
	local tiers: { number } = {}
	local rarities: { [number]: Catalogue.Rarity } = {}
	for tier, id in items do
		local item = Catalogue.item(id) :: Catalogue.Item
		if item.category ~= "Title" then
			table.insert(tiers, tier)
			rarities[tier] = item.rarity
		end
	end
	table.sort(tiers)
	return tiers, rarities
end

describe("Seasons", function()
	it("runs season 1 for 6 weeks from Monday 14 December 2026, then season 2", function()
		expect(Seasons.numberAt(utc(2026, 12, 13, 23, 59))).toBe(0)
		expect(Seasons.numberAt(utc(2026, 12, 14))).toBe(1)
		expect(Seasons.numberAt(utc(2027, 1, 24, 23, 59))).toBe(1)
		expect(Seasons.numberAt(utc(2027, 1, 25))).toBe(2)
		expect(Seasons.startsAt(1)).toBe(utc(2026, 12, 14))
		expect(Seasons.endsAt(1)).toBe(utc(2027, 1, 25))
		expect(Seasons.startsAt(2)).toBe(Seasons.endsAt(1))
	end)

	it("starts and ends every season on a Monday at 00:00 UTC", function()
		for number = 1, 10 do
			local starts = Seasons.startsAt(number)
			expect(Calendar.weekStartsAt(Calendar.weekOf(starts))).toBe(starts)
			expect(Seasons.numberAt(starts)).toBe(number)
			expect(Seasons.numberAt(starts - 1)).toBe(number - 1)
		end
	end)

	it("has season 1's rewards, and no season without them", function()
		local season = Seasons.get(1) :: Seasons.Season
		expect(season.name).toBe("Splashdown")
		expect(Seasons.get(0)).toBeNil()
		expect(Seasons.get(Seasons.count() + 1)).toBeNil()
	end)

	it("gives a cosmetic on every 5th free tier, mostly Common and Rare, with an Epic at tiers 15 and 30", function()
		local season = Seasons.get(1) :: Seasons.Season
		local tiers, rarities = tiersOf(season.free)
		expect(tiers).toEqual({ 5, 10, 15, 20, 25, 30 })
		expect(rarities[15]).toBe("Epic")
		expect(rarities[30]).toBe("Epic")
		for _, tier in { 5, 10, 20, 25 } do
			expect(rarities[tier] == "Common" or rarities[tier] == "Rare").toBe(true)
		end
	end)

	it("gives a premium cosmetic on every 2nd tier from tier 1, with a Legendary at tiers 15 and 30", function()
		local season = Seasons.get(1) :: Seasons.Season
		local tiers, rarities = tiersOf(season.premium)
		expect(#tiers).toBe(15)
		expect(tiers[1]).toBe(1)
		expect(tiers[15]).toBe(30)
		for index = 2, 14 do
			expect(tiers[index] - tiers[index - 1]).toBe(2)
		end
		expect(rarities[15]).toBe("Legendary")
		expect(rarities[30]).toBe("Legendary")
		for tier, rarity in rarities do
			if tier ~= 15 and tier ~= 30 then
				expect(rarity == "Rare" or rarity == "Epic").toBe(true)
			end
		end
	end)

	it("only gives Battle Pass items, each on one tier, and titles only on the free track", function()
		local season = Seasons.get(1) :: Seasons.Season
		local seen: { [string]: boolean } = {}
		for _, items in { season.free, season.premium } do
			for tier, id in items do
				local item = Catalogue.item(id) :: Catalogue.Item
				expect(item).never.toBeNil()
				expect(item.source).toBe("Pass")
				expect(seen[id]).toBeNil()
				seen[id] = true
				expect(tier >= 1 and tier <= 30).toBe(true)
			end
		end
		for _, id in season.premium do
			expect((Catalogue.item(id) :: Catalogue.Item).category ~= "Title").toBe(true)
		end
		-- Every Battle Pass item in the catalogue is on some season's pass.
		for _, item in Catalogue.all() do
			if item.source == "Pass" then
				expect(seen[item.id]).toBe(true)
			end
		end
	end)

	it("finds where an item is in a season", function()
		local track, tier = Seasons.find(1, "glove_kraken")
		expect(track).toBe("Premium")
		expect(tier).toBe(30)
		track, tier = Seasons.find(1, "glove_coconut")
		expect(track).toBe("Free")
		expect(tier).toBe(5)
		track = Seasons.find(1, "glove_ocean")
		expect(track).toBeNil()
		track = Seasons.find(2, "glove_kraken")
		expect(track).toBeNil()
	end)
end)
