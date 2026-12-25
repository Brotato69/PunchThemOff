--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PlayerProfile = require(script.Parent.PlayerProfile)
local ShopDesk = require(script.Parent.ShopDesk)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function item(id: string): Catalogue.Item
	local found = Catalogue.item(id)
	assert(found ~= nil, `{id} is in the catalogue`)
	return found
end

-- Something the desk remembers (on the screen this is one of Vide's sources).
local function source(first: string): any
	local kept = first
	return function(words: string?): string
		kept = if words ~= nil then words else kept
		return kept
	end
end

-- A shop with a pretend server that answers when the test says so, for a player with these coins.
local function open(coins: number)
	local view = { coins = coins, locker = Cosmetics.newLocker() }
	local asked: { string } = {}
	local said: { string } = {}
	local server: thread? = nil
	local loaded = true
	local function ask(words: string): string
		table.insert(asked, words)
		server = coroutine.running()
		return coroutine.yield()
	end
	local desk = ShopDesk.new({
		source = source,
		profile = function(): PlayerProfile.View?
			return if loaded then view :: any else nil
		end,
		buy = function(id: string): string
			return ask(`buy {id}`)
		end,
		equip = function(category: Catalogue.Category, id: string): string
			return ask(`equip {category} {id}`)
		end,
		say = function(words: string)
			table.insert(said, words)
		end,
	})
	return {
		desk = desk,
		view = view,
		asked = asked,
		said = said,
		answer = function(result: string)
			local thread = server
			assert(thread ~= nil, "the server was asked something")
			server = nil
			task.spawn(thread, result)
		end,
		unload = function()
			loaded = false
		end,
	}
end

describe("ShopDesk", function()
	it("buys a cheap item at once, and says what the server answered", function()
		local shop = open(700)
		shop.desk.press(item("glove_lime"))
		expect(shop.asked).toEqual({ "buy glove_lime" })
		expect(shop.desk.waitingFor()).toBe("glove_lime")
		expect(shop.desk.asking()).toBeNil()
		shop.answer("Bought")
		expect(shop.desk.waitingFor()).toBe("")
		expect(shop.said).toEqual({ "Bought! You're using it now" })
	end)

	it("changes no coins or items itself: only the server does", function()
		local shop = open(700)
		shop.desk.press(item("glove_lime"))
		shop.answer("Bought")
		expect(shop.view.coins).toBe(700)
		expect(Cosmetics.owns(shop.view.locker, "glove_lime")).toBe(false)
		expect(shop.desk.action(item("glove_lime"))).toBe("Buy")
	end)

	it("asks before an expensive item, and buys it only after yes", function()
		local shop = open(5000)
		shop.desk.press(item("glove_gold"))
		expect(shop.asked).toEqual({})
		expect(shop.desk.asking()).toBe(item("glove_gold"))
		shop.desk.confirm()
		expect(shop.asked).toEqual({ "buy glove_gold" })
		-- The question stays until the server has answered.
		expect(shop.desk.asking()).toBe(item("glove_gold"))
		shop.answer("Bought")
		expect(shop.desk.asking()).toBeNil()
		expect(shop.said).toEqual({ "Bought! You're using it now" })
	end)

	it("forgets the question after no, but cannot call off a purchase on its way", function()
		local shop = open(5000)
		shop.desk.press(item("glove_gold"))
		shop.desk.cancel()
		expect(shop.desk.asking()).toBeNil()
		shop.desk.confirm()
		expect(shop.asked).toEqual({})

		shop.desk.press(item("glove_gold"))
		shop.desk.confirm()
		shop.desk.cancel()
		expect(shop.desk.asking()).toBe(item("glove_gold"))
		-- Pressing yes twice buys once.
		shop.desk.confirm()
		expect(shop.asked).toEqual({ "buy glove_gold" })
		shop.answer("Failed")
		expect(shop.desk.asking()).toBeNil()
		expect(shop.said).toEqual({ "Something went wrong, please try again" })
	end)

	it("tells a player who is short of coins how many more they need, without asking the server", function()
		local shop = open(2450)
		shop.desk.press(item("glove_gold"))
		expect(shop.desk.asking()).toBeNil()
		expect(shop.asked).toEqual({})
		expect(shop.said).toEqual({ "You need 1,550 more coins" })
	end)

	it("looks at the coins again when the player says yes", function()
		local shop = open(4000)
		shop.desk.press(item("glove_gold"))
		shop.view.coins = 3999
		shop.desk.confirm()
		expect(shop.asked).toEqual({})
		expect(shop.desk.asking()).toBeNil()
		expect(shop.said).toEqual({ "You need 1 more coin" })
	end)

	it("puts on what the player owns, and says nothing when that worked", function()
		local shop = open(0)
		shop.view.locker.owned.glove_ocean = true
		shop.desk.press(item("glove_ocean"))
		expect(shop.asked).toEqual({ "equip Glove glove_ocean" })
		expect(shop.desk.waitingFor()).toBe("glove_ocean")
		shop.answer("Equipped")
		expect(shop.desk.waitingFor()).toBe("")
		expect(shop.said).toEqual({})
	end)

	it("does nothing with what the player is wearing, or what is not sold for coins", function()
		local shop = open(5000)
		shop.desk.press(item("glove_classic"))
		shop.desk.press(item("glove_lava"))
		shop.desk.press(item("glove_galaxy"))
		expect(shop.asked).toEqual({})
		expect(shop.said).toEqual({})
	end)

	it("lets no second press through while an answer is on its way", function()
		local shop = open(5000)
		shop.desk.press(item("glove_lime"))
		shop.desk.press(item("glove_lime"))
		shop.desk.press(item("spring_candy"))
		shop.desk.press(item("glove_gold"))
		expect(shop.asked).toEqual({ "buy glove_lime" })
		expect(shop.desk.asking()).toBeNil()
		shop.answer("TooFast")
		expect(shop.said).toEqual({ "Slow down a little" })
		shop.desk.press(item("spring_candy"))
		expect(shop.asked).toEqual({ "buy glove_lime", "buy spring_candy" })
	end)

	it("forgets the question when the shop closes, and still hears a late answer", function()
		local shop = open(5000)
		shop.desk.press(item("glove_gold"))
		shop.desk.close()
		expect(shop.desk.asking()).toBeNil()

		shop.desk.press(item("glove_gold"))
		shop.desk.confirm()
		shop.desk.close()
		expect(shop.desk.waitingFor()).toBe("glove_gold")
		shop.answer("InMatch")
		expect(shop.desk.waitingFor()).toBe("")
		expect(shop.said).toEqual({ "The shop is closed during a match" })
	end)

	it("asks for a little patience while the player's data is not there", function()
		local shop = open(5000)
		shop.unload()
		expect(shop.desk.action(item("glove_lime"))).toBe("Loading")
		expect(shop.desk.coins()).toBe(0)
		shop.desk.press(item("glove_lime"))
		expect(shop.asked).toEqual({})
		expect(shop.said).toEqual({ "Your data is still loading, try again in a moment" })
	end)
end)
