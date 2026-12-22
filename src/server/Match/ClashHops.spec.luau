--!strict

-- Tests the hop back from a glove clash on a small made-up character, with a made-up clock and a made-up "who controls
-- the movement" that writes down what it was asked to do. Nothing here waits for the physics: the tests look at where
-- each step tells the character to be.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClashRules = require(ReplicatedStorage.Shared.Game.ClashRules)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local CharacterControl = require(script.Parent.CharacterControl)
local ClashHops = require(script.Parent.ClashHops)

local afterEach = JestGlobals.afterEach
local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local GLOVE: Config.GloveSettings = table.clone(Config.glove)
GLOVE.clashHopDistance = 2.5
GLOVE.clashHopHeight = 1.5
GLOVE.clashHopSeconds = 0.35

-- Far from anything else in the test place.
local START = Vector3.new(500, 300, 500)

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 1e-3
end

describe("ClashHops", function()
	local character: Model
	local root: Part
	local humanoid: Humanoid
	local events: { string }
	local control: CharacterControl.Control
	local now: number
	local hops: ClashHops.ClashHops
	local floor: Part?

	beforeEach(function()
		character = Instance.new("Model")
		character.Name = "Hopper"
		humanoid = Instance.new("Humanoid")
		-- An R6 body: its feet are 3 studs below the middle of its root part (half the root's height, and 2-stud legs).
		humanoid.RigType = Enum.HumanoidRigType.R6
		humanoid.Parent = character
		root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Size = Vector3.new(2, 2, 1)
		root.Anchored = true
		root.CFrame = CFrame.lookAt(START, START + Vector3.new(0, 0, -1))
		root.Parent = character
		character.PrimaryPart = root
		character.Parent = Workspace

		events = {}
		control = CharacterControl.new({
			takeOver = function(): boolean
				table.insert(events, "takeOver")
				return true
			end,
			isTakenOver = function(): boolean
				return true
			end,
			giveBack = function()
				table.insert(events, "giveBack")
			end,
		})
		now = 100
		hops = ClashHops.new({
			control = control,
			glove = GLOVE,
			now = function(): number
				return now
			end,
		})
		floor = nil
	end)

	afterEach(function()
		character:Destroy()
		if floor ~= nil then
			floor:Destroy()
		end
	end)

	-- Puts a floor right under the character's feet.
	local function addFloor(under: Vector3)
		local part = Instance.new("Part")
		part.Anchored = true
		part.Size = Vector3.new(20, 1, 20)
		-- Its top is where the feet are, 3 studs below the middle of the root part.
		part.Position = under - Vector3.new(0, 3.5, 0)
		part.Parent = Workspace
		floor = part
	end

	-- The hop's mover: where it tells the character to be.
	local function mover(): AlignPosition
		local attachment = root:FindFirstChild("ClashHop")
		local found = if attachment ~= nil then attachment:FindFirstChild("ClashHopMover") else nil
		assert(found ~= nil and found:IsA("AlignPosition"), "the hop has no mover")
		return found
	end

	it("hops a body straight back from where the gloves met, held by the server and facing the clash", function()
		-- The gloves met 2 studs ahead of the player: they hop back along +Z.
		expect(hops.hop(character, START + Vector3.new(0, 0.5, -2))).toBe(true)
		expect(hops.isHopping(character)).toBe(true)
		expect(character:GetAttribute(ClashRules.HOP_ATTRIBUTE)).toBe(true)
		expect(control.isHeld(character)).toBe(true)
		expect(events).toEqual({ "takeOver" })
		expect(near(mover().Position, START)).toBe(true)
		local attachment = root:FindFirstChild("ClashHop") :: Attachment
		local turner = attachment:FindFirstChild("ClashHopTurner") :: AlignOrientation
		expect(near(turner.CFrame.LookVector, Vector3.new(0, 0, -1))).toBe(true)
	end)

	it("moves the body along the hop at every step: back, and up in the middle", function()
		hops.hop(character, START + Vector3.new(0, 0, -2))
		now += 0.175
		hops.step(now)
		expect(near(mover().Position, START + Vector3.new(0, 1.5, 1.25))).toBe(true)
	end)

	it("lands standing still on the floor and gives the body back", function()
		addFloor(START + Vector3.new(0, 0, 2.5))
		hops.hop(character, START + Vector3.new(0, 0, -2))
		now += 0.4
		hops.step(now)
		-- The last step goes to the very end of the hop, on the ground again...
		expect(near(mover().Position, START + Vector3.new(0, 0, 2.5))).toBe(true)
		expect(hops.isHopping(character)).toBe(true)
		-- ...and at the next one it has landed.
		root.CFrame = CFrame.new(START + Vector3.new(0, 0, 2.5))
		now += 1 / 60
		hops.step(now)
		expect(hops.isHopping(character)).toBe(false)
		expect(character:GetAttribute(ClashRules.HOP_ATTRIBUTE)).toBeNil()
		expect(root:FindFirstChild("ClashHop")).toBeNil()
		expect(control.isHeld(character)).toBe(false)
		expect(events).toEqual({ "takeOver", "giveBack" })
		expect(root.AssemblyLinearVelocity.Magnitude < 1e-3).toBe(true)
	end)

	it("lets a body that hopped off the platform fall on in the arc of the hop", function()
		root.Anchored = false
		hops.hop(character, START + Vector3.new(0, 0, -2))
		now += 0.4
		hops.step(now)
		root.CFrame = CFrame.new(START + Vector3.new(0, 0, 2.5))
		now += 1 / 60
		hops.step(now)
		expect(hops.isHopping(character)).toBe(false)
		local falling = root.AssemblyLinearVelocity
		expect(near(falling, ClashRules.hopEndVelocity(Vector3.new(0, 0, 1), GLOVE))).toBe(true)
	end)

	it("ends the hop at once where the body is when it is hit", function()
		hops.hop(character, START + Vector3.new(0, 0, -2))
		now += 0.1
		hops.step(now)
		hops.stop(character)
		expect(hops.isHopping(character)).toBe(false)
		expect(character:GetAttribute(ClashRules.HOP_ATTRIBUTE)).toBeNil()
		expect(root:FindFirstChild("ClashHop")).toBeNil()
		expect(control.isHeld(character)).toBe(false)
		-- Stopping a body that is not hopping does nothing.
		hops.stop(character)
		expect(events).toEqual({ "takeOver", "giveBack" })
	end)

	it("gives the hop up when something else moved the body far away (back to the lobby, say)", function()
		hops.hop(character, START + Vector3.new(0, 0, -2))
		root.CFrame = CFrame.new(START + Vector3.new(0, 0, 40))
		now += 0.1
		hops.step(now)
		expect(hops.isHopping(character)).toBe(false)
		expect(control.isHeld(character)).toBe(false)
	end)

	it("forgets a body that died or was removed during the hop", function()
		hops.hop(character, START + Vector3.new(0, 0, -2))
		humanoid.Health = 0
		now += 0.1
		hops.step(now)
		expect(hops.isHopping(character)).toBe(false)
		expect(control.isHeld(character)).toBe(false)
	end)

	it("does not hop a body that is dead or has no root part", function()
		humanoid.Health = 0
		expect(hops.hop(character, START)).toBe(false)
		local empty = Instance.new("Model")
		Instance.new("Humanoid").Parent = empty
		expect(hops.hop(empty, START)).toBe(false)
		expect(hops.isHopping(character)).toBe(false)
		expect(events).toEqual({})
		empty:Destroy()
	end)

	it("starts a new hop from where the body is when it clashes again mid-hop", function()
		hops.hop(character, START + Vector3.new(0, 0, -2))
		root.CFrame = CFrame.new(START + Vector3.new(0, 1, 1))
		-- This time the gloves met to its side, at +X: it hops along -X.
		expect(hops.hop(character, START + Vector3.new(3, 1, 1))).toBe(true)
		now += 0.35
		hops.step(now)
		expect(near(mover().Position, START + Vector3.new(-2.5, 1, 1))).toBe(true)
		expect(#root:GetChildren()).toBe(1)
	end)
end)
