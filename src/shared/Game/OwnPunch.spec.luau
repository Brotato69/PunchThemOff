--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local OwnPunch = require(script.Parent.OwnPunch)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Out and back takes 0.5 s, a miss keeps the player 0.2 s longer, and the hop of a clash lasts 0.35 s.
local GLOVE: Config.GloveSettings = table.clone(Config.glove)
GLOVE.extendTime = 0.25
GLOVE.retractTime = 0.25
GLOVE.missRecovery = 0.2
GLOVE.clashHopSeconds = 0.35

describe("OwnPunch", function()
	it("keeps the player in place until the glove is back, and a moment longer for a miss", function()
		local own = OwnPunch.new(GLOVE)
		expect(own.isLocked(10)).toBe(false)
		expect(own.press(10)).toBe(1)
		expect(own.isLocked(10)).toBe(true)
		expect(own.isLocked(10.69)).toBe(true)
		expect(own.isLocked(10.71)).toBe(false)
	end)

	it("starts no new punch while the last one is not over, and numbers every punch", function()
		local own = OwnPunch.new(GLOVE)
		expect(own.press(10)).toBe(1)
		expect(own.press(10.3)).toBeNil()
		expect(own.press(10.69)).toBeNil()
		expect(own.press(10.71)).toBe(2)
	end)

	it("frees a player whose punch hit as soon as the glove is back", function()
		local own = OwnPunch.new(GLOVE)
		local press = own.press(10) :: number
		own.landed(press)
		expect(own.isLocked(10.49)).toBe(true)
		expect(own.isLocked(10.51)).toBe(false)
		expect(own.press(10.51)).toBe(press + 1)
	end)

	it("frees them at once when word of a hit comes after the glove is back", function()
		local own = OwnPunch.new(GLOVE)
		local press = own.press(10) :: number
		expect(own.isLocked(10.6)).toBe(true)
		own.landed(press)
		expect(own.isLocked(10.6)).toBe(false)
	end)

	it("keeps a player whose gloves clashed until the glove is back and they have landed from the hop", function()
		local own = OwnPunch.new(GLOVE)
		local press = own.press(10) :: number
		expect(own.clashed(press, 10.1)).toBe(true)
		expect(own.isLocked(10.44)).toBe(true)
		expect(own.isLocked(10.46)).toBe(false)
		expect(own.press(10.44)).toBeNil()
		expect(own.press(10.46)).toBe(press + 1)
	end)

	it("does not free them from a clash early for a hit the same punch made", function()
		local own = OwnPunch.new(GLOVE)
		local press = own.press(10) :: number
		own.clashed(press, 10.4)
		own.landed(press)
		expect(own.isLocked(10.7)).toBe(true)
		expect(own.isLocked(10.76)).toBe(false)
	end)

	it("lets a player walk at once when the server stopped the punch, and punch when the glove is back", function()
		local own = OwnPunch.new(GLOVE)
		local press = own.press(10) :: number
		expect(own.stopped(press, 10.1)).toBe(true)
		expect(own.isLocked(10.1)).toBe(false)
		expect(own.press(10.34)).toBeNil()
		expect(own.press(10.36)).toBe(press + 1)
	end)

	it("never makes a player wait longer because their punch was stopped near its end", function()
		local own = OwnPunch.new(GLOVE)
		local press = own.press(10) :: number
		expect(own.stopped(press, 10.65)).toBe(true)
		expect(own.press(10.71)).toBe(press + 1)
	end)

	it("ignores word of an earlier punch", function()
		local own = OwnPunch.new(GLOVE)
		local old = own.press(10) :: number
		local new = own.press(10.8) :: number
		own.landed(old)
		expect(own.isLocked(11.4)).toBe(true)
		expect(own.stopped(old, 10.9)).toBe(false)
		expect(own.isLocked(10.9)).toBe(true)
		expect(own.clashed(old, 10.9)).toBe(false)
		expect(own.isLocked(11.4)).toBe(true)
		expect(own.isLocked(11.51)).toBe(false)
		expect(own.press(11.51)).toBe(new + 1)
	end)

	it("starts a new body free, and ignores word of the old body's punch", function()
		local own = OwnPunch.new(GLOVE)
		local old = own.press(10) :: number
		own.reset()
		expect(own.isLocked(10.1)).toBe(false)
		expect(own.clashed(old, 10.1)).toBe(false)
		expect(own.isLocked(10.1)).toBe(false)
		-- The new body can punch at once, and its punch has a number of its own.
		local new = own.press(10.2) :: number
		expect(new > old).toBe(true)
		own.landed(old)
		expect(own.isLocked(10.8)).toBe(true)
	end)
end)
