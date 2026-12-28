--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PayoutLayout = require(script.Parent.PayoutLayout)
local UiScale = require(script.Parent.UiScale)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The HUD's size in its own units on a screen of this many pixels (Roblox's own bar takes the top 58).
local function areaOf(width: number, height: number): Vector2
	return Vector2.new(width, height - 58) / UiScale.forHeight(height)
end

-- The card's edges on the screen: left, top, right and bottom.
local function edges(layout: PayoutLayout.Layout): (number, number, number, number)
	local half = layout.size * layout.scale / 2
	local middle = layout.middle
	return middle.X - half.X, middle.Y - half.Y, middle.X + half.X, middle.Y + half.Y
end

-- Phones held sideways: the part of the screen Roblox gives the game, in pixels. The first is the smallest.
local PHONES = { { 705, 338 }, { 667, 375 }, { 749, 388 }, { 844, 390 }, { 932, 430 } }
-- The most lines a payout can have.
local MOST_LINES = 8

describe("PayoutLayout", function()
	it("is a tall card on the right, a little below the middle, on a computer", function()
		local area = areaOf(1920, 1080)
		local layout = PayoutLayout.of(area, 6, 0, 3)
		expect(layout.low).toBe(false)
		expect(layout.scale).toBe(1)
		expect(layout.size).toEqual(Vector2.new(330, 82 + 3 * 28 + 88))
		expect(layout.middle.X).toBeCloseTo(area.X - 14 - 165, 3)
		expect(layout.middle.Y).toBeCloseTo(0.6 * area.Y, 3)
	end)

	it("stays on the screen with every line there can be, on every computer screen", function()
		for _, screen in { { 1920, 1080 }, { 1366, 768 }, { 1280, 720 }, { 700, 900 } } do
			local area = areaOf(screen[1], screen[2])
			for lines = 1, MOST_LINES do
				local _, top, right, bottom = edges(PayoutLayout.of(area, 6, 0, lines))
				expect(top).toBeGreaterThanOrEqual(6)
				expect(right).toBeLessThanOrEqual(area.X)
				expect(bottom).toBeLessThanOrEqual(area.Y)
			end
		end
	end)

	it("stays above the punch and jump buttons on a tablet", function()
		for _, screen in { { 1024, 768 }, { 1180, 820 }, { 1366, 1024 } } do
			local area = areaOf(screen[1], screen[2])
			local under = 240 / UiScale.forHeight(screen[2])
			for lines = 1, MOST_LINES do
				local _, top, _, bottom = edges(PayoutLayout.of(area, 6, under, lines))
				expect(top).toBeGreaterThanOrEqual(6)
				expect(bottom).toBeLessThanOrEqual(area.Y - under + 0.01)
			end
		end
	end)

	it("lies between the menu buttons and the thumb's buttons on a phone, below what is at the top", function()
		for _, screen in PHONES do
			local area = areaOf(screen[1], screen[2])
			-- Below the banner, with two reward pop-ups under it.
			local above = 6 + 66 + 8 + 136 + 8
			-- On a phone the punch button starts 187 pixels from the right edge.
			local punchLeft = area.X - 187 / 0.7
			for lines = 1, 5 do
				local layout = PayoutLayout.of(area, above, 0, lines)
				local left, top, right, bottom = edges(layout)
				expect(layout.low).toBe(true)
				expect(layout.scale).toBeGreaterThan(0.95)
				-- (The menu buttons end at 154.)
				expect(left).toBeGreaterThan(154)
				expect(right).toBeLessThan(punchLeft)
				expect(top).toBeGreaterThanOrEqual(above - 0.01)
				expect(bottom).toBeLessThanOrEqual(area.Y)
			end
		end
	end)

	it("draws a card with every line there can be a little smaller on a phone, never on top of the pop-ups", function()
		for _, screen in PHONES do
			local area = areaOf(screen[1], screen[2])
			local above = 6 + 66 + 8 + 136 + 8
			local layout = PayoutLayout.of(area, above, 0, MOST_LINES)
			local _, top = edges(layout)
			expect(layout.scale).toBeGreaterThan(0.6)
			expect(top).toBeGreaterThanOrEqual(above - 0.01)
		end
	end)
end)
