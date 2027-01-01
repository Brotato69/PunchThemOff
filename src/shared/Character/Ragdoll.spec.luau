--!strict

-- Tests the ragdoll against a small made-up character with the same kind of joints as a real one. (Adapted from
-- Bombastic's test; getting up is quicker here and can be stopped by a new hit.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Config = require(script.Parent.Parent.Config)
local Climbing = require(script.Parent.Climbing)
local Ragdoll = require(script.Parent.Ragdoll)

local afterEach = JestGlobals.afterEach
local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function makePart(name: string, parent: Instance, x: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(1, 1, 1)
	part.Position = Vector3.new(x, 50, 0)
	part.Parent = parent
	return part
end

local function joint(name: string, part0: Part, part1: Part)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.Parent = part0
end

local function countOf(character: Instance, className: string): number
	local count = 0
	for _, descendant in character:GetDescendants() do
		if descendant:IsA(className) then
			count += 1
		end
	end
	return count
end

local function makeFloor(topY: number): Part
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(200, 1, 200)
	floor.Position = Vector3.new(0, topY - 0.5, 0)
	floor.Parent = workspace
	return floor
end

local function quick(): Config.RagdollSettings
	local settings = table.clone(Config.ragdoll)
	settings.standUpSeconds = 0.05
	settings.settleSeconds = 0.05
	return settings
end

describe("Ragdoll", function()
	local character: Model
	local humanoid: Humanoid
	local root: Part
	local settings: Config.RagdollSettings

	beforeEach(function()
		settings = quick()

		character = Instance.new("Model")
		character.Name = "TestCharacter"
		humanoid = Instance.new("Humanoid")
		humanoid.Parent = character

		root = makePart("HumanoidRootPart", character, 0)
		local lowerTorso = makePart("LowerTorso", character, 1)
		local upperTorso = makePart("UpperTorso", character, 2)
		local head = makePart("Head", character, 3)
		local arm = makePart("LeftUpperArm", character, 4)
		character.PrimaryPart = root

		joint("RootJoint", root, lowerTorso)
		joint("Waist", lowerTorso, upperTorso)
		joint("Neck", upperTorso, head)
		joint("LeftShoulder", upperTorso, arm)

		character.Parent = workspace
	end)

	afterEach(function()
		character:Destroy()
	end)

	it("makes a character limp by loosening every joint except the root joint", function()
		expect(Ragdoll.knock(character, Vector3.new(0, 50, 0), settings)).toBe(true)

		expect(Ragdoll.isLimp(character)).toBe(true)
		expect(countOf(character, "BallSocketConstraint")).toBe(3)
		expect(countOf(character, "NoCollisionConstraint")).toBe(3)
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("Motor6D") then
				expect(descendant.Enabled).toBe(descendant.Name == "RootJoint")
			end
		end
	end)

	it("throws every part of the character with the given velocity", function()
		local impulse = Vector3.new(10, 60, -5)
		Ragdoll.knock(character, impulse, settings)
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("BasePart") then
				expect(descendant.AssemblyLinearVelocity).toEqual(impulse)
			end
		end
	end)

	it("does not add the loose joints twice when a character is hit twice", function()
		Ragdoll.knock(character, Vector3.new(0, 50, 0), settings)
		Ragdoll.knock(character, Vector3.new(0, 20, 0), settings)
		expect(countOf(character, "BallSocketConstraint")).toBe(3)
	end)

	it("puts everything back when the character stands up", function()
		Ragdoll.knock(character, Vector3.new(0, 50, 0), settings)
		expect(Ragdoll.standUp(character, settings)).toBe(true)

		expect(Ragdoll.isLimp(character)).toBe(false)
		expect(countOf(character, "BallSocketConstraint")).toBe(0)
		expect(countOf(character, "NoCollisionConstraint")).toBe(0)
		expect(countOf(character, "Attachment")).toBe(0)
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("Motor6D") then
				expect(descendant.Enabled).toBe(true)
			end
			if descendant:IsA("BasePart") then
				expect(descendant.Anchored).toBe(false)
			end
		end
		expect(humanoid.AutoRotate).toBe(true)
	end)

	it("stands the character upright on the floor below it", function()
		local floor = makeFloor(46)
		Ragdoll.knock(character, Vector3.zero, settings)
		character:PivotTo(CFrame.new(0, 48, 0) * CFrame.Angles(math.rad(90), 0, 0))
		Ragdoll.standUp(character, settings)

		local expected = 46 + humanoid.HipHeight + root.Size.Y / 2 + settings.floorGap
		expect(math.abs(root.Position.Y - expected) < 0.05).toBe(true)
		expect(root.CFrame.UpVector:Dot(Vector3.yAxis) > 0.99).toBe(true)
		floor:Destroy()
	end)

	it("lets a character that stood up go without the speed of its throw", function()
		Ragdoll.knock(character, Vector3.new(30, 40, 0), settings)
		Ragdoll.standUp(character, settings)
		expect(root.AssemblyLinearVelocity.Magnitude < 0.5).toBe(true)
	end)

	it("stops standing up when the character is hit again, and leaves it limp and loose", function()
		local slow = quick()
		slow.standUpSeconds = 0.5
		Ragdoll.knock(character, Vector3.zero, settings)

		local stood: boolean? = nil
		task.spawn(function()
			stood = Ragdoll.standUp(character, slow)
		end)
		task.wait(0.1)
		expect(character:GetAttribute(Ragdoll.RECOVERING_ATTRIBUTE)).toBe(true)
		expect(root.Anchored).toBe(true)

		Ragdoll.knock(character, Vector3.new(0, 30, 0), settings)
		task.wait(0.1)
		expect(stood).toBe(false)
		expect(Ragdoll.isLimp(character)).toBe(true)
		expect(root.Anchored).toBe(false)
		expect(character:GetAttribute(Ragdoll.RECOVERING_ATTRIBUTE)).toBeNil()

		-- It can still get up properly afterwards.
		expect(Ragdoll.standUp(character, settings)).toBe(true)
		expect(Ragdoll.isLimp(character)).toBe(false)
	end)

	it("holds off the stiff fall just after standing up, then allows it again", function()
		Ragdoll.knock(character, Vector3.zero, settings)
		Ragdoll.standUp(character, settings)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.FallingDown)).toBe(false)
		expect(character:GetAttribute(Ragdoll.RECOVERING_ATTRIBUTE)).toBe(true)
		task.wait(settings.settleSeconds + 0.1)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.FallingDown)).toBe(true)
		expect(character:GetAttribute(Ragdoll.RECOVERING_ATTRIBUTE)).toBeNil()
	end)

	it("does not lose the stiff fall when hit again while still settling", function()
		Ragdoll.knock(character, Vector3.zero, settings)
		Ragdoll.standUp(character, settings)
		Ragdoll.knock(character, Vector3.zero, settings)
		Ragdoll.standUp(character, settings)
		task.wait(settings.settleSeconds + 0.1)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.FallingDown)).toBe(true)
	end)

	it("keeps the humanoid from leaving the limp state by landing, and allows it again afterwards", function()
		Ragdoll.knock(character, Vector3.zero, settings)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Running)).toBe(false)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Landed)).toBe(false)
		Ragdoll.standUp(character, settings)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Running)).toBe(true)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Landed)).toBe(true)
	end)

	it("does not let a character that may not climb do so after a knock-down", function()
		Climbing.switchOff(humanoid)
		Ragdoll.knock(character, Vector3.zero, settings)
		Ragdoll.standUp(character, settings)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Climbing)).toBe(false)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Running)).toBe(true)
	end)

	it("lets a limp character still die, so landing in the water puts it out", function()
		Ragdoll.knock(character, Vector3.zero, settings)
		expect(humanoid:GetStateEnabled(Enum.HumanoidStateType.Dead)).toBe(true)
	end)

	it("keeps the root part on the body when Roblox takes it off a limp character that dies", function()
		Ragdoll.knock(character, Vector3.zero, settings)
		expect(countOf(character, "WeldConstraint")).toBe(1)
		expect(humanoid.BreakJointsOnDeath).toBe(false)
		local rootJoint = root:FindFirstChild("RootJoint") :: Motor6D
		local lowerTorso = character:FindFirstChild("LowerTorso") :: Part
		rootJoint.Enabled = false
		expect(lowerTorso.AssemblyRootPart).toBe(root.AssemblyRootPart)
		rootJoint.Enabled = true
		Ragdoll.standUp(character, settings)
		expect(countOf(character, "WeldConstraint")).toBe(0)
		expect(humanoid.BreakJointsOnDeath).toBe(true)
	end)

	it("stops the root part from colliding while limp, and restores it afterwards", function()
		root.CanCollide = true
		Ragdoll.knock(character, Vector3.zero, settings)
		expect(root.CanCollide).toBe(false)
		Ragdoll.standUp(character, settings)
		expect(root.CanCollide).toBe(true)
	end)

	it("knows whether there is floor close under the character", function()
		Ragdoll.knock(character, Vector3.zero, settings)
		character:PivotTo(CFrame.new(0, 50, 0))
		expect(Ragdoll.isOverFloor(character, settings)).toBe(false)
		local floor = makeFloor(49)
		expect(Ragdoll.isOverFloor(character, settings)).toBe(true)
		floor:Destroy()
	end)

	it("lets a character that was never hit simply carry on", function()
		expect(Ragdoll.standUp(character, settings)).toBe(true)
		expect(countOf(character, "BallSocketConstraint")).toBe(0)
	end)

	it("does nothing to something that is not a character", function()
		local notACharacter = Instance.new("Model")
		expect(Ragdoll.knock(notACharacter, Vector3.one, settings)).toBe(false)
		notACharacter:Destroy()
	end)
end)

-- Newer characters are built from AnimationConstraint joints instead of Motor6D joints.
describe("Ragdoll with an AnimationConstraint character", function()
	local character: Model
	local waist: AnimationConstraint
	local neck: AnimationConstraint
	local rootJoint: AnimationConstraint
	local settings: Config.RagdollSettings

	local function attach(part: Part, name: string): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Parent = part
		return attachment
	end

	local function link(name: string, part0: Part, part1: Part): AnimationConstraint
		local constraint = Instance.new("AnimationConstraint")
		constraint.Name = name
		constraint.Attachment0 = attach(part0, name .. "RigAttachment")
		constraint.Attachment1 = attach(part1, name .. "RigAttachment")
		constraint.Parent = part1
		return constraint
	end

	beforeEach(function()
		settings = quick()

		character = Instance.new("Model")
		character.Name = "TestCharacter"
		Instance.new("Humanoid").Parent = character

		local root = makePart("HumanoidRootPart", character, 0)
		local lowerTorso = makePart("LowerTorso", character, 1)
		local upperTorso = makePart("UpperTorso", character, 2)
		local head = makePart("Head", character, 3)
		character.PrimaryPart = root

		rootJoint = link("Root", root, lowerTorso)
		waist = link("Waist", lowerTorso, upperTorso)
		neck = link("Neck", upperTorso, head)

		character.Parent = workspace
	end)

	afterEach(function()
		character:Destroy()
	end)

	it("loosens every joint except the root joint", function()
		Ragdoll.knock(character, Vector3.new(0, 50, 0), settings)

		expect(Ragdoll.isLimp(character)).toBe(true)
		expect(countOf(character, "BallSocketConstraint")).toBe(2)
		expect(rootJoint.Enabled).toBe(true)
		expect(waist.Enabled).toBe(false)
		expect(neck.Enabled).toBe(false)
	end)

	it("keeps the root part on the body when Roblox takes it off a limp character that dies", function()
		-- (This is how the root joint of a real avatar is: as stiff as a weld.)
		rootJoint.IsKinematic = true
		Ragdoll.knock(character, Vector3.zero, settings)
		expect(countOf(character, "WeldConstraint")).toBe(1)
		Ragdoll.standUp(character, settings)
		expect(countOf(character, "WeldConstraint")).toBe(0)
	end)

	it("puts the joints back when the character stands up", function()
		Ragdoll.knock(character, Vector3.new(0, 50, 0), settings)
		Ragdoll.standUp(character, settings)

		expect(Ragdoll.isLimp(character)).toBe(false)
		expect(rootJoint.Enabled).toBe(true)
		expect(waist.Enabled).toBe(true)
		expect(neck.Enabled).toBe(true)
		expect(countOf(character, "BallSocketConstraint")).toBe(0)
		expect(countOf(character, "NoCollisionConstraint")).toBe(0)
	end)

	it("lets the humanoid lose its neck joint while limp, and requires it again afterwards", function()
		local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
		expect(humanoid.RequiresNeck).toBe(true)
		Ragdoll.knock(character, Vector3.zero, settings)
		expect(humanoid.RequiresNeck).toBe(false)
		Ragdoll.standUp(character, settings)
		expect(humanoid.RequiresNeck).toBe(true)
	end)

	it("uses the loose joints a character already has instead of adding a second set", function()
		local existing = Instance.new("BallSocketConstraint")
		existing.Attachment0 = waist.Attachment0
		existing.Attachment1 = waist.Attachment1
		existing.Enabled = false
		existing.Parent = (waist.Attachment1 :: Attachment).Parent

		Ragdoll.knock(character, Vector3.new(0, 50, 0), settings)
		expect(existing.Enabled).toBe(true)
		expect(countOf(character, "BallSocketConstraint")).toBe(2)

		Ragdoll.standUp(character, settings)
		expect(existing.Enabled).toBe(false)
		expect(countOf(character, "BallSocketConstraint")).toBe(1)
	end)
end)
