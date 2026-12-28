--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Rules = require(script.Parent.FirstPunchRules)
local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect
describe("FirstPunchRules", function()
	it("limits hints to the authored zone, including rotated zones", function()
		local frame = CFrame.new(5, 1, 1) * CFrame.Angles(0, math.pi / 2, 0)
		expect(Rules.inside(frame, Vector3.new(10, 8, 4), frame.Position)).toBe(true)
		expect(Rules.inside(frame, Vector3.new(10, 8, 4), frame:PointToWorldSpace(Vector3.new(0, 0, 3)))).toBe(false)
	end)
	it("animates from dummy center to water without overshoot", function()
		local a, b = Vector3.new(0, 4, 0), Vector3.new(10, -2, 0)
		local start = Rules.flight(a, b, 0)
		local middle = Rules.flight(a, b, Rules.FLIGHT_SECONDS / 2)
		local finish = Rules.flight(a, b, 10)
		expect(start).toEqual(a)
		expect(middle.Y > (a.Y + b.Y) / 2).toBe(true)
		expect(finish).toEqual(b)
	end)
end)
