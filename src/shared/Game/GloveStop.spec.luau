--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local GloveStop = require(script.Parent.GloveStop)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local glove = Config.glove
local settings = Config.effects
local HELD = Vector3.new(3, 20, -8)
local EAST = Vector3.xAxis
local RADIUS = glove.hitRadius + glove.bodyContactTolerance

-- A body of one chest, 2 wide, 2 high and 1 deep, whose front is this many studs in front of where the glove is held,
-- and this far to the side.
local function chest(front: number, side: number?): (AdaptiveHitboxes.Snapshot, Vector3)
	local middle = HELD + EAST * (front + 0.5) + Vector3.zAxis * (side or 0)
	return AdaptiveHitboxes.snapshot({ { frame = CFrame.new(middle), size = Vector3.new(1, 2, 2) } }), middle
end

-- The stop of a glove that goes all the way out and touches that body on its way.
local function stopAt(front: number, side: number?): (GloveStop.Stop, Vector3)
	local body, middle = chest(front, side)
	local point = AdaptiveHitboxes.firstContact(HELD, HELD + EAST * glove.reach, { body }, RADIUS)
	assert(point ~= nil, "the glove touches it")
	return GloveStop.new(HELD, EAST, point, middle, glove, settings), middle
end

describe("GloveStop", function()
	it("stops the glove against the body it touched, pressed in a little", function()
		local stop, place = stopAt(4)
		expect(math.abs(GloveStop.limit(stop, EAST, place) - (4 - RADIUS + settings.pressStuds)) < 1e-2).toBe(true)
	end)

	it("knows how far out a glove was that only touched the side of a body", function()
		-- The nearest point of the chest is 0.5 studs aside: the glove gets further before it touches that.
		local stop, place = stopAt(4, 1.5)
		local touched = 4 - math.sqrt(RADIUS * RADIUS - 0.25)
		expect(math.abs(GloveStop.limit(stop, EAST, place) - (touched + settings.pressStuds)) < 1e-2).toBe(true)
	end)

	it("lets the glove of somebody who stands right against a body press in just as far", function()
		local stop, place = stopAt(-0.5)
		expect(GloveStop.limit(stop, EAST, place)).toBe(settings.pressStuds)
	end)

	it("goes along with a body that flies off, and never passes it", function()
		local stop, place = stopAt(4)
		local before = GloveStop.limit(stop, EAST, place)
		expect(math.abs(GloveStop.limit(stop, EAST, place + Vector3.new(3, 2, 0)) - before - 3) < 1e-3).toBe(true)
		-- Up or to the side is no further away.
		expect(math.abs(GloveStop.limit(stop, EAST, place + Vector3.new(0, 5, 4)) - before) < 1e-3).toBe(true)
	end)

	it("is not pushed back by a body that comes closer", function()
		local stop, place = stopAt(4)
		expect(GloveStop.limit(stop, EAST, place - EAST * 2)).toBe(GloveStop.limit(stop, EAST, place))
	end)

	it("stops a glove that is on its way out long before it is all the way out", function()
		local stop, place = stopAt(1)
		expect(GloveStop.limit(stop, EAST, place) < PunchRules.extension(glove.extendTime / 2, glove)).toBe(true)
	end)
end)
