--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local UiScale = require(script.Parent.UiScale)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("UiScale", function()
	it("draws the HUD at full size on the screen it was laid out for", function()
		expect(UiScale.forHeight(900)).toBe(1)
	end)

	it("shrinks it on shorter screens", function()
		expect(UiScale.forHeight(720)).toBeCloseTo(0.8, 5)
	end)

	it("keeps it big enough for a thumb on a phone", function()
		-- A phone held sideways is about 330 to 390 pixels tall.
		expect(UiScale.forHeight(390)).toBe(0.7)
		expect(UiScale.forHeight(330)).toBe(0.7)
	end)

	it("grows it only a little on a big monitor", function()
		expect(UiScale.forHeight(1020)).toBeCloseTo(1020 / 900, 5)
		expect(UiScale.forHeight(2160)).toBe(1.25)
	end)

	it("draws it at full size while the screen size is not known", function()
		expect(UiScale.forHeight(0)).toBe(1)
		expect(UiScale.forHeight(0 / 0)).toBe(1)
	end)

	it("calls every phone held sideways short, and no tablet, computer or television", function()
		-- (Roblox's own bar takes the top 58 pixels.)
		local function short(width: number, height: number): boolean
			return UiScale.isShort(Vector2.new(width, height - 58) / UiScale.forHeight(height))
		end
		for _, phone in { { 568, 320 }, { 667, 375 }, { 705, 338 }, { 844, 390 }, { 932, 430 } } do
			expect(short(phone[1], phone[2])).toBe(true)
		end
		for _, other in { { 1024, 768 }, { 1180, 820 }, { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 700, 900 } } do
			expect(short(other[1], other[2])).toBe(false)
		end
	end)

	it("gives a menu window its largest size on a big enough screen, below the banner", function()
		-- A 1080p screen: the HUD is drawn at 1.2, so it has 1600 x 900 of its own units.
		local size, middle = UiScale.window(Vector2.new(1600, 900), Vector2.new(760, 560))
		expect(size).toEqual(Vector2.new(760, 560))
		expect(middle).toBe(80 + 405)
	end)

	it("lets a menu window go over the banner on a short screen, clear of the buttons on the left", function()
		-- A small phone held sideways, 667 x 375 pixels, at the smallest scale of 0.7.
		local area = Vector2.new(667, 375) / 0.7
		local size, middle = UiScale.window(area, Vector2.new(760, 560))
		expect(size.X).toBeCloseTo(area.X - 260, 5)
		expect(size.Y).toBeCloseTo(area.Y - 20, 5)
		expect(middle - size.Y / 2).toBeCloseTo(10, 5)
	end)

	it("never gives a menu window a size below nothing", function()
		-- Narrower than the buttons on both sides, and shorter than the room kept above and below.
		local size = UiScale.window(Vector2.new(100, 15), Vector2.new(760, 560))
		expect(size).toEqual(Vector2.new(0, 0))
	end)
end)
