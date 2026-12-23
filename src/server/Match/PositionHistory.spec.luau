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
	it("returns the snapshots from one moment to another, newest first", function()
		local history = PositionHistory.new(1)
		local body = Instance.new("Model")
		for time = 1, 5 do
			history.record(body, time, at(time))
		end
		expect(history.during(body, 2, 4)).toEqual({ at(4), at(3), at(2) })
		expect(history.during(body, 4.5, 9)).toEqual({ at(5) })
	end)

	it("returns the last snapshot before when nothing was noted in that time (the server was busy)", function()
		local history = PositionHistory.new(1)
		local body = Instance.new("Model")
		history.record(body, 1, at(1))
		history.record(body, 2, at(2))
		history.record(body, 3, at(3))
		expect(history.during(body, 2.2, 2.8)).toEqual({ at(2) })
		expect(history.during(body, 3.1, 3.2)).toEqual({ at(3) })
	end)

	it("returns the first snapshot when the time asked for is before all of them", function()
		local history = PositionHistory.new(1)
		local body = Instance.new("Model")
		history.record(body, 3, at(3))
		history.record(body, 4, at(4))
		expect(history.during(body, 1, 2)).toEqual({ at(3) })
	end)

	it("knows nothing about a body it never saw", function()
		local history = PositionHistory.new(1)
		expect(history.during(Instance.new("Model"), 0, 10)).toEqual({})
	end)

	it("forgets snapshots that are too old", function()
		local history = PositionHistory.new(0.5)
		local body = Instance.new("Model")
		body.Parent = workspace
		history.record(body, 1, at(1))
		history.record(body, 1.2, at(2))
		history.record(body, 1.6, at(3))
		history.prune(1.6)
		expect(history.during(body, 0, 10)).toEqual({ at(3), at(2) })
		body:Destroy()
	end)

	it("forgets a body at once when asked (the referee put it back)", function()
		local history = PositionHistory.new(5)
		local body = Instance.new("Model")
		body.Parent = workspace
		history.record(body, 1, at(1))
		history.forget(body)
		expect(history.during(body, 0, 10)).toEqual({})
		history.record(body, 2, at(2))
		expect(history.during(body, 0, 10)).toEqual({ at(2) })
		body:Destroy()
	end)

	it("never keeps more than a few dozen snapshots of one body", function()
		local history = PositionHistory.new(1000)
		local body = Instance.new("Model")
		for step = 1, 100 do
			history.record(body, step, at(step))
		end
		local kept = history.during(body, 0, 1000)
		expect(#kept).toBe(48)
		expect(kept[1]).toEqual(at(100))
	end)

	it("forgets bodies that were removed", function()
		local history = PositionHistory.new(5)
		local body = Instance.new("Model")
		history.record(body, 1, at(0))
		history.prune(1)
		expect(history.during(body, 0, 10)).toEqual({})
	end)
end)
