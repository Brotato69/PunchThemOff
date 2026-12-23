--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PositionHistory = require(script.Parent.PositionHistory)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- One body part, a cube of 1 stud, at `x` along the X axis.
local function at(x: number): AdaptiveHitboxes.Snapshot
	return AdaptiveHitboxes.snapshot({ { frame = CFrame.new(x, 0, 0), size = Vector3.one } })
end

describe("PositionHistory", function()
	it("returns the snapshots from a moment on, newest first", function()
		local history = PositionHistory.new(1)
		local body = Instance.new("Model")
		history.record(body, 1, at(1))
		history.record(body, 2, at(2))
		history.record(body, 3, at(3))
		expect(history.since(body, 2)).toEqual({ at(3), at(2) })
	end)

	it("knows nothing about a body it never saw", function()
		local history = PositionHistory.new(1)
		expect(history.since(Instance.new("Model"), 0)).toEqual({})
	end)

	it("forgets snapshots that are too old", function()
		local history = PositionHistory.new(0.5)
		local body = Instance.new("Model")
		body.Parent = workspace
		history.record(body, 1, at(1))
		history.record(body, 1.2, at(2))
		history.record(body, 1.6, at(3))
		history.prune(1.6)
		expect(history.since(body, 0)).toEqual({ at(3), at(2) })
		body:Destroy()
	end)

	it("forgets a body at once when asked (it was put back or moved by the server)", function()
		local history = PositionHistory.new(5)
		local body = Instance.new("Model")
		body.Parent = workspace
		history.record(body, 1, at(1))
		history.forget(body)
		expect(history.since(body, 0)).toEqual({})
		history.record(body, 2, at(2))
		expect(history.since(body, 0)).toEqual({ at(2) })
		body:Destroy()
	end)

	it("never keeps more than a few dozen snapshots of one body", function()
		local history = PositionHistory.new(1000)
		local body = Instance.new("Model")
		for step = 1, 100 do
			history.record(body, step, at(step))
		end
		local kept = history.since(body, 0)
		expect(#kept).toBe(32)
		expect(kept[1]).toEqual(at(100))
	end)

	it("forgets bodies that were removed", function()
		local history = PositionHistory.new(5)
		local body = Instance.new("Model")
		history.record(body, 1, at(0))
		history.prune(1)
		expect(history.since(body, 0)).toEqual({})
	end)
end)
