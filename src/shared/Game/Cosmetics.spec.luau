--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function wallet(coins: number): Cosmetics.Wallet
	return { coins = coins, locker = Cosmetics.newLocker() }
end

-- The ids in a set, sorted, to compare in one go.
local function ids(set: { [string]: boolean }): { string }
	local list: { string } = {}
	for id in set do
		table.insert(list, id)
	end
	table.sort(list)
	return list
end

describe("Cosmetics", function()
	it("starts a player with the free defaults on, and comic text and title empty", function()
		local locker = Cosmetics.newLocker()
		expect(locker.equipped).toEqual({
			Glove = "glove_classic",
			Spring = "spring_steel",
			HitEffect = "hit_star",
			Splash = "splash_classic",
			ComicText = "",
			Title = "",
		})
		expect(Cosmetics.owns(locker, "glove_classic")).toBe(true)
		expect(Cosmetics.owns(locker, "glove_ocean")).toBe(false)
	end)

	it("buys a shop item: the coins go, the item is owned and new", function()
		local mine = wallet(250)
		expect(Cosmetics.buy(mine, "glove_ocean")).toBe("Bought")
		expect(mine.coins).toBe(50)
		expect(Cosmetics.owns(mine.locker, "glove_ocean")).toBe(true)
		expect(ids(mine.locker.unseen)).toEqual({ "glove_ocean" })
	end)

	it("does not buy without enough coins, or twice", function()
		local mine = wallet(599)
		expect(Cosmetics.buy(mine, "glove_lime")).toBe("TooPoor")
		expect(mine.coins).toBe(599)
		expect(Cosmetics.buy(mine, "glove_ocean")).toBe("Bought")
		expect(Cosmetics.buy(mine, "glove_ocean")).toBe("Owned")
		expect(mine.coins).toBe(399)
	end)

	it("sells only shop items for coins", function()
		local mine = wallet(100000)
		for _, id in { "glove_classic", "glove_lava", "glove_galaxy", "title_wins10", "nothing", "" } do
			expect(Cosmetics.buy(mine, id)).toBe("NotForSale")
		end
		expect(mine.coins).toBe(100000)
	end)

	it("equips owned items in their own slot only", function()
		local mine = wallet(1000)
		Cosmetics.buy(mine, "glove_ocean")
		local locker = mine.locker
		expect(Cosmetics.equip(locker, "Glove", "glove_ocean")).toBe("Equipped")
		expect(locker.equipped.Glove).toBe("glove_ocean")
		expect(Cosmetics.equip(locker, "Glove", "glove_lime")).toBe("NotOwned")
		expect(Cosmetics.equip(locker, "Spring", "glove_ocean")).toBe("WrongSlot")
		expect(Cosmetics.equip(locker, "Glove", "nothing")).toBe("WrongSlot")
		expect(locker.equipped.Glove).toBe("glove_ocean")
		expect(Cosmetics.equip(locker, "Glove", "glove_classic")).toBe("Equipped")
	end)

	it("can empty only the comic text and title slots", function()
		local locker = Cosmetics.newLocker()
		expect(Cosmetics.equip(locker, "ComicText", "")).toBe("Equipped")
		expect(Cosmetics.equip(locker, "Title", "")).toBe("Equipped")
		expect(Cosmetics.equip(locker, "Glove", "")).toBe("WrongSlot")
		expect(locker.equipped.Glove).toBe("glove_classic")
	end)

	it("repairs a broken locker", function()
		expect(Cosmetics.repair(nil)).toEqual(Cosmetics.newLocker())
		expect(Cosmetics.repair("junk")).toEqual(Cosmetics.newLocker())
		local repaired = Cosmetics.repair({
			owned = { glove_ocean = true, old_item = true, [5] = true, spring_candy = "yes" },
			equipped = { Glove = "glove_ocean", Spring = "spring_candy", HitEffect = "glove_ocean", ComicText = "" },
			unseen = "junk",
		})
		expect(ids(repaired.owned)).toEqual({ "glove_ocean", "old_item" })
		expect(repaired.equipped).toEqual({
			Glove = "glove_ocean",
			-- Not owned: back to the default.
			Spring = "spring_steel",
			-- Not a hit effect: back to the default.
			HitEffect = "hit_star",
			Splash = "splash_classic",
			ComicText = "",
			Title = "",
		})
		expect(repaired.unseen).toEqual({})
	end)

	it("clears what is new in one category only", function()
		local mine = wallet(1000)
		Cosmetics.buy(mine, "glove_ocean")
		Cosmetics.buy(mine, "spring_candy")
		expect(Cosmetics.isNew(mine.locker, "Glove")).toBe(true)
		expect(Cosmetics.markSeen(mine.locker, "Glove")).toBe(true)
		expect(Cosmetics.isNew(mine.locker, "Glove")).toBe(false)
		expect(Cosmetics.isNew(mine.locker, "Spring")).toBe(true)
		expect(Cosmetics.markSeen(mine.locker, "Glove")).toBe(false)
	end)

	it("gives titles at their milestones, once", function()
		local locker = Cosmetics.newLocker()
		expect(Cosmetics.unlockTitles(locker, { wins = 9, knockOffs = 24, questSets = 0 })).toEqual({})
		expect(Cosmetics.unlockTitles(locker, { wins = 50, knockOffs = 25, questSets = 1 })).toEqual({
			"title_wins10",
			"title_wins50",
			"title_ko25",
			"title_quests1",
		})
		expect(Cosmetics.unlockTitles(locker, { wins = 51, knockOffs = 30, questSets = 4 })).toEqual({})
		expect(Cosmetics.isNew(locker, "Title")).toBe(true)
		expect(Cosmetics.equip(locker, "Title", "title_wins50")).toBe("Equipped")
		expect(Cosmetics.equip(locker, "Title", "title_wins100")).toBe("NotOwned")
	end)

	it("never gives a Battle Pass title for a number reached: only the pass gives those", function()
		local locker = Cosmetics.newLocker()
		local earned = Cosmetics.unlockTitles(locker, { wins = 9999, knockOffs = 9999, questSets = 9999 })
		expect(#earned).toBe(12)
		expect(earned).never.toContain("title_beach")
		expect(locker.owned.title_beach).toBeNil()
	end)

	it("grants an earned item once", function()
		local locker = Cosmetics.newLocker()
		expect(Cosmetics.grant(locker, "glove_lava")).toBe(true)
		expect(Cosmetics.grant(locker, "glove_lava")).toBe(false)
		expect(Cosmetics.grant(locker, "glove_classic")).toBe(false)
		expect(Cosmetics.grant(locker, "nothing")).toBe(false)
		expect(Cosmetics.equip(locker, "Glove", "glove_lava")).toBe("Equipped")
	end)

	it("knows when the shop has something the player can afford", function()
		expect(Cosmetics.canAffordSomething(wallet(199))).toBe(false)
		expect(Cosmetics.canAffordSomething(wallet(200))).toBe(true)
		local mine = wallet(1000)
		for _, id in { "glove_ocean", "spring_candy", "hit_ice", "splash_bubbles", "text_classic" } do
			expect(Cosmetics.buy(mine, id)).toBe("Bought")
		end
		-- Every Common is owned, and 0 coins are left.
		expect(mine.coins).toBe(0)
		mine.coins = 599
		expect(Cosmetics.canAffordSomething(mine)).toBe(false)
		mine.coins = 600
		expect(Cosmetics.canAffordSomething(mine)).toBe(true)
	end)

	it("knows which of the shop's tabs has something the player can afford", function()
		local mine = wallet(200)
		expect(Cosmetics.canAffordSomething(mine, "Glove")).toBe(true)
		expect(Cosmetics.canAffordSomething(mine, "Title")).toBe(false)
		expect(Cosmetics.buy(mine, "glove_ocean")).toBe("Bought")
		-- The only Common glove is owned, and the next costs 600; a Common spring costs 200.
		mine.coins = 599
		expect(Cosmetics.canAffordSomething(mine, "Glove")).toBe(false)
		expect(Cosmetics.canAffordSomething(mine, "Spring")).toBe(true)
	end)

	it("knows when anything in the Locker is new", function()
		local mine = wallet(200)
		expect(Cosmetics.anyNew(mine.locker)).toBe(false)
		expect(Cosmetics.buy(mine, "glove_ocean")).toBe("Bought")
		expect(Cosmetics.anyNew(mine.locker)).toBe(true)
		Cosmetics.markSeen(mine.locker, "Glove")
		expect(Cosmetics.anyNew(mine.locker)).toBe(false)
		-- An item that is no longer in the catalogue is never shown, so it is never new.
		mine.locker.unseen.old_item = true
		expect(Cosmetics.anyNew(mine.locker)).toBe(false)
	end)

	it("lists what the player owns first in the Locker, each part in the catalogue's order", function()
		local locker = Cosmetics.newLocker()
		Cosmetics.grant(locker, "glove_lava")
		Cosmetics.grant(locker, "glove_ocean")
		local order: { string } = {}
		for _, item in Cosmetics.lockerOrder(locker, "Glove") do
			table.insert(order, item.id)
		end
		expect(order).toEqual({
			"glove_classic",
			"glove_ocean",
			"glove_lava",
			"glove_lime",
			"glove_coconut",
			"glove_shark",
			"glove_gold",
			"glove_galaxy",
			"glove_coral",
			"glove_jelly",
			"glove_tiki",
			"glove_kraken",
		})
		-- Putting something on moves nothing.
		Cosmetics.equip(locker, "Glove", "glove_lava")
		expect(Cosmetics.lockerOrder(locker, "Glove")[3].id).toBe("glove_lava")
	end)

	it("picks the same featured items all week, only from the shop", function()
		local first = Cosmetics.featured(2972, 3)
		expect(#first).toBe(3)
		local again = Cosmetics.featured(2972, 3)
		local seenSets: { [string]: boolean } = {}
		for index, item in first do
			expect(again[index].id).toBe(item.id)
			expect(item.source).toBe("Shop")
		end
		for week = 2972, 2981 do
			local names: { string } = {}
			for _, item in Cosmetics.featured(week, 3) do
				table.insert(names, item.id)
			end
			seenSets[table.concat(names, ",")] = true
		end
		local different = 0
		for _ in seenSets do
			different += 1
		end
		expect(different > 1).toBe(true)
	end)

	it("asks to confirm only the expensive items", function()
		expect(Cosmetics.needsConfirm(600)).toBe(false)
		expect(Cosmetics.needsConfirm(1500)).toBe(true)
		expect(Cosmetics.needsConfirm(4000)).toBe(true)
	end)

	it("reads what a player wears from the attributes on them, and the default for anyone else", function()
		local player = Instance.new("Folder")
		expect(Cosmetics.wornBy(player, "Glove")).toBe("glove_classic")
		expect(Cosmetics.wornBy(player, "ComicText")).toBe("")
		player:SetAttribute(Cosmetics.attribute("Glove"), "glove_lava")
		player:SetAttribute(Cosmetics.attribute("ComicText"), "text_bonk")
		expect(Cosmetics.wornBy(player, "Glove")).toBe("glove_lava")
		expect(Cosmetics.wornBy(player, "ComicText")).toBe("text_bonk")
		-- A test fighter or the training dummy has no player.
		expect(Cosmetics.wornBy(nil, "Splash")).toBe("splash_classic")
		player:Destroy()
	end)

	it("shows a comic text set's light, medium and heavy word for the 1st, 2nd and 3rd punch", function()
		local look = Catalogue.comicLook("text_classic")
		assert(look ~= nil, "text_classic is a comic text set")
		expect(Cosmetics.comicWord(look, 0)).toBe("POW!")
		expect(Cosmetics.comicWord(look, 33)).toBe("POW!")
		expect(Cosmetics.comicWord(look, 66)).toBe("BAM!")
		expect(Cosmetics.comicWord(look, 99)).toBe("WHAM!")
		expect(Cosmetics.comicWord(look, 140)).toBe("WHAM!")
	end)
end)
