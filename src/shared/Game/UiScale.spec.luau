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
end)
