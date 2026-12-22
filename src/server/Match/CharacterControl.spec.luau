--!strict

-- Tests who controls a character against a small made-up character, with a made-up "who controls the movement" that
-- writes down what it was asked to do.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local CharacterControl = require(script.Parent.CharacterControl)

local afterEach = JestGlobals.afterEach
local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("CharacterControl", function()
	local character: Model
	local events: { string }
	local taken: boolean
	local control: CharacterControl.Control

	beforeEach(function()
		character = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = character
		character.PrimaryPart = root
		character.Parent = workspace

		events = {}
		taken = true
		control = CharacterControl.new({
			takeOver = function(): boolean
				table.insert(events, "takeOver")
				taken = true
				return true
			end,
			isTakenOver = function(): boolean
				return taken
			end,
			giveBack = function()
				table.insert(events, "giveBack")
			end,
		})
	end)

	afterEach(function()
		character:Destroy()
	end)

	it("takes over a character and gives it back once the reason is gone", function()
		control.hold(character, "Locked")
		expect(control.isHeld(character)).toBe(true)
		control.release(character, "Locked")
		expect(control.isHeld(character)).toBe(false)
		expect(events).toEqual({ "takeOver", "giveBack" })
	end)

	it("keeps hold of a character until every reason is gone", function()
		control.hold(character, "Locked")
		control.hold(character, "Limp")
		control.release(character, "Limp")
		expect(control.isHeld(character)).toBe(true)
		expect(events).toEqual({ "takeOver", "takeOver" })

		control.release(character, "Locked")
		expect(control.isHeld(character)).toBe(false)
		expect(events).toEqual({ "takeOver", "takeOver", "giveBack" })
	end)

	it("tells whether a character is held for any reason but one", function()
		control.hold(character, "Airborne")
		expect(control.isHeld(character)).toBe(true)
		expect(control.isHeld(character, "Airborne")).toBe(false)
		control.hold(character, "Limp")
		expect(control.isHeld(character, "Airborne")).toBe(true)
	end)

	it("takes over again every time it is asked, as new pieces of the character may have appeared", function()
		control.hold(character, "Limp")
		control.hold(character, "Limp")
		expect(events).toEqual({ "takeOver", "takeOver" })
	end)

	it("gives back nothing for a character that was never held", function()
		control.release(character, "Locked")
		expect(events).toEqual({})
	end)

	it("gives back nothing for a character that is gone", function()
		control.hold(character, "Airborne")
		character.Parent = nil
		control.release(character, "Airborne")
		expect(events).toEqual({ "takeOver" })
	end)

	it("takes a held character over again when Roblox handed it back", function()
		control.hold(character, "Locked")
		control.enforce()
		expect(events).toEqual({ "takeOver" })

		taken = false
		control.enforce()
		expect(events).toEqual({ "takeOver", "takeOver" })
		expect(taken).toBe(true)
	end)

	it("leaves a character alone that is not held any more", function()
		control.hold(character, "Locked")
		control.release(character, "Locked")
		taken = false
		control.enforce()
		expect(events).toEqual({ "takeOver", "giveBack" })
	end)

	it("does not take over something that is not a character", function()
		local notACharacter = Instance.new("Model")
		notACharacter.Parent = workspace
		control.hold(notACharacter, "Locked")
		expect(events).toEqual({})
		notACharacter:Destroy()
	end)
end)
