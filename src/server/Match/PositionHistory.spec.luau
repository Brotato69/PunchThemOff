--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PositionHistory = require(script.Parent.PositionHistory)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("PositionHistory", function()
	it("returns the positions from a moment on, oldest first", function()
		local history = PositionHistory.new(1)
		local body = Instance.new("Model")
		history.record(body, 1, Vector3.new(1, 0, 0))
		history.record(body, 2, Vector3.new(2, 0, 0))
		history.record(body, 3, Vector3.new(3, 0, 0))
		expect(history.since(body, 2)).toEqual({ Vector3.new(2, 0, 0), Vector3.new(3, 0, 0) })
	end)

	it("knows nothing about a body it never saw", function()
		local history = PositionHistory.new(1)
		expect(history.since(Instance.new("Model"), 0)).toEqual({})
	end)

	it("forgets positions that are too old", function()
		local history = PositionHistory.new(0.5)
		local body = Instance.new("Model")
		body.Parent = workspace
		history.record(body, 1, Vector3.new(1, 0, 0))
		history.record(body, 1.2, Vector3.new(2, 0, 0))
		history.record(body, 1.6, Vector3.new(3, 0, 0))
		history.prune(1.6)
		expect(history.since(body, 0)).toEqual({ Vector3.new(2, 0, 0), Vector3.new(3, 0, 0) })
		body:Destroy()
	end)

	it("forgets bodies that were removed", function()
		local history = PositionHistory.new(5)
		local body = Instance.new("Model")
		history.record(body, 1, Vector3.zero)
		history.prune(1)
		expect(history.since(body, 0)).toEqual({})
	end)
end)
