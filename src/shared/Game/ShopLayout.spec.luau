--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ShopLayout = require(script.Parent.ShopLayout)
local UiScale = require(script.Parent.UiScale)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Roblox's own bar at the top, in pixels: the HUD is drawn below it.
local TOP_BAR = 58

-- The HUD's drawing area on a screen of this many pixels, in the HUD's units.
local function areaOf(width: number, height: number): Vector2
	return Vector2.new(width, height - TOP_BAR) / UiScale.forHeight(height)
end

-- Screens players have, from a computer to a small phone held sideways, and a few odd windows.
local SCREENS: { { name: string, area: Vector2 } } = {
	{ name = "a 1080p monitor", area = areaOf(1920, 1080) },
	{ name = "a 1440p monitor", area = areaOf(2560, 1440) },
	{ name = "a small laptop", area = areaOf(1366, 768) },
	{ name = "a 720p television", area = areaOf(1280, 720) },
	{ name = "a tablet", area = areaOf(1180, 820) },
	{ name = "a small tablet", area = areaOf(1024, 768) },
	{ name = "a phone", area = areaOf(844, 390) },
	{ name = "a wide phone", area = areaOf(915, 412) },
	{ name = "a small phone", area = areaOf(667, 375) },
	{ name = "a tiny phone", area = areaOf(568, 320) },
	{ name = "a narrow window", area = areaOf(700, 900) },
	{ name = "a short, wide window", area = areaOf(1168, 353) },
}

describe("ShopLayout", function()
	it("is the design's 1,000 by 620 on a computer, with the tabs in a column", function()
		for _, area in { areaOf(1920, 1080), areaOf(2560, 1440), areaOf(1366, 768), areaOf(1280, 720) } do
			local layout = ShopLayout.of(area)
			expect(layout.size).toEqual(Vector2.new(1000, 620))
			expect(layout.column).toBe(true)
			expect(layout.covers).toBe(false)
			expect(layout.panel > 0).toBe(true)
		end
	end)

	it("keeps the column on a tablet, a little narrower where it has to", function()
		expect(ShopLayout.of(areaOf(1180, 820)).size).toEqual(Vector2.new(1000, 620))
		local small = ShopLayout.of(areaOf(1024, 768))
		expect(small.column).toBe(true)
		expect(small.size.X).toBeCloseTo(1200 - 260, 0)
		expect(small.size.Y).toBe(620)
	end)

	it("lays the tabs in a strip on a phone held sideways, with the chosen item beside the cards", function()
		for _, area in { areaOf(844, 390), areaOf(915, 412), areaOf(667, 375) } do
			local layout = ShopLayout.of(area)
			expect(layout.column).toBe(false)
			expect(layout.panel > 0).toBe(true)
			-- Tall enough for a card with its picture, name, rarity and button.
			expect(layout.page.Y >= 230).toBe(true)
		end
	end)

	it("lies over the buttons on the left where it would get too narrow beside them", function()
		local small = ShopLayout.of(areaOf(667, 375))
		expect(small.covers).toBe(true)
		expect(small.size.X).toBeCloseTo(667 / 0.7 - 20, 0)
		-- A wide screen has room for both.
		expect(ShopLayout.of(areaOf(915, 412)).covers).toBe(false)
	end)

	it("opens the chosen item over the cards where there is no room beside them", function()
		local narrow = ShopLayout.of(areaOf(700, 900))
		expect(narrow.column).toBe(false)
		expect(narrow.panel).toBe(0)
	end)

	it("stays on the screen, and its page inside the window, on every screen", function()
		for _, screen in SCREENS do
			local layout = ShopLayout.of(screen.area)
			expect(layout.size.X <= screen.area.X).toBe(true)
			expect(layout.middle - layout.size.Y / 2 >= 0).toBe(true)
			expect(layout.middle + layout.size.Y / 2 <= screen.area.Y).toBe(true)
			expect(layout.page.X > layout.panel).toBe(true)
			expect(layout.page.X < layout.size.X).toBe(true)
			expect(layout.page.Y < layout.size.Y - layout.header).toBe(true)
		end
	end)

	it("never gets a size below nothing", function()
		local layout = ShopLayout.of(Vector2.new(5, 5))
		expect(layout.size).toEqual(Vector2.zero)
		expect(layout.page).toEqual(Vector2.zero)
		expect(layout.panel).toBe(0)
	end)

	it("puts as many cards side by side as fit, and lets them fill the row", function()
		-- Three of 150 and two gaps of 10 fit exactly.
		expect({ ShopLayout.cards(470, 150, 10, 4) }).toEqual({ 3, 150 })
		-- A little too narrow for three: two, each wider.
		expect({ ShopLayout.cards(469, 150, 10, 4) }).toEqual({ 2, 229 })
		-- Room for five, but no more than four are asked for.
		expect({ ShopLayout.cards(830, 150, 10, 4) }).toEqual({ 4, 200 })
		-- There is always one, however narrow the row.
		expect({ ShopLayout.cards(90, 150, 10, 4) }).toEqual({ 1, 90 })
		expect({ ShopLayout.cards(0, 150, 10, 4) }).toEqual({ 1, 0 })
	end)

	it("lets the tabs of a strip fill it, or scroll when they do not fit", function()
		-- 100 + 50 + 50 and two gaps of 10 leave room to grow by a half.
		expect(ShopLayout.tabWidths(320, { 100, 50, 50 }, 10)).toEqual({ 150, 75, 75 })
		expect(ShopLayout.tabWidths(150, { 100, 50, 50 }, 10)).toEqual({ 100, 50, 50 })
		expect(ShopLayout.tabWidths(150, {}, 10)).toEqual({})
	end)
end)
