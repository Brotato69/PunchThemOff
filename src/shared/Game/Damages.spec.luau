--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Damages = require(script.Parent.Damages)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Damages", function()
	it("keeps a player's damage under their UserId as text", function()
		expect(Damages.bodyId(Instance.new("Model"), 123)).toBe("123")
	end)

	it("keeps another body's damage under its own id", function()
		local dummy = Instance.new("Model")
		dummy:SetAttribute(Damages.BODY_ID_ATTRIBUTE, "Dummy")
		expect(Damages.bodyId(dummy, nil)).toBe("Dummy")
		expect(Damages.bodyId(Instance.new("Model"), nil)).toBeNil()
	end)

	it("sets one body's damage without changing the old list", function()
		local before = { ["1"] = 20 }
		local after = Damages.with(before, "2", 40)
		expect(after).toEqual({ ["1"] = 20, ["2"] = 40 })
		expect(before).toEqual({ ["1"] = 20 })
	end)

	it("takes a body off the list at 0%", function()
		expect(Damages.with({ ["1"] = 20 }, "1", 0)).toEqual({})
	end)
end)
