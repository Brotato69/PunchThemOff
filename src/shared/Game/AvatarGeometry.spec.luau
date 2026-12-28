--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(script.Parent.AdaptiveHitboxes)
local AvatarGeometry = require(script.Parent.AvatarGeometry)
local Config = require(script.Parent.Parent.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local PunchRules = require(script.Parent.PunchRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local FORWARD = Vector3.new(0, 0, -1)

-- A body with a chest of this size, its middle at `at`.
local function bodyWith(rig: Enum.HumanoidRigType, chestName: string, size: Vector3, at: Vector3): (Model, Humanoid)
	local model = Instance.new("Model")
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = rig
	humanoid.Parent = model
	local chest = Instance.new("Part")
	chest.Name = chestName
	chest.Size = size
	chest.CFrame = CFrame.new(at)
	chest.Parent = model
	return model, humanoid
end

-- Where a body facing forward holds its glove.
local function heldBy(model: Model, humanoid: Humanoid): Vector3
	local middle = AvatarGeometry.punchOrigin(model, humanoid, FORWARD)
	assert(middle ~= nil, "it has a chest")
	return PunchRules.heldPosition(middle, FORWARD, Config.glove)
end

describe("AvatarGeometry.punchOrigin", function()
	it("holds the glove of a standard avatar where it always was: 2 studs in front, half a stud up", function()
		local model, humanoid = bodyWith(Enum.HumanoidRigType.R6, "Torso", Vector3.new(2, 2, 1), Vector3.new(3, 10, 5))
		local held = heldBy(model, humanoid)
		expect(held.X).toBeCloseTo(3, 4)
		expect(held.Y).toBeCloseTo(10.5, 4)
		expect(held.Z).toBeCloseTo(3, 4)
		model:Destroy()
	end)

	it("holds it just as far in front of any other chest, at the same share of its height", function()
		for _, size in { Vector3.new(1, 1, 0.5), Vector3.new(2, 2, 1), Vector3.new(4, 4, 2), Vector3.new(3, 1.5, 3) } do
			local model, humanoid = bodyWith(Enum.HumanoidRigType.R15, "UpperTorso", size, Vector3.new(0, 10, 0))
			local held = heldBy(model, humanoid)
			local front = -size.Z / 2
			expect(front - held.Z).toBeCloseTo(1.5, 4)
			expect(held.Y).toBeCloseTo(10 + size.Y / 4, 4)
			-- The glove shoots out as far for everyone.
			local out = PunchRules.glovePosition(held, FORWARD, Config.glove.reach)
			expect((out - held).Magnitude).toBeCloseTo(8, 4)
			model:Destroy()
		end
	end)

	it("measures the chest along the punch, whichever way the chest is turned", function()
		local model, humanoid = bodyWith(Enum.HumanoidRigType.R15, "UpperTorso", Vector3.new(2, 2, 1), Vector3.zero)
		local chest = AvatarGeometry.chest(model, humanoid)
		assert(chest ~= nil, "it has a chest")
		-- Turned a quarter: its 2-stud side faces the punch.
		chest.CFrame = CFrame.Angles(0, math.rad(90), 0)
		expect(heldBy(model, humanoid).Z).toBeCloseTo(-1 - 1.5, 4)
		model:Destroy()
	end)

	it("gives a body without a chest no glove", function()
		local model, humanoid = bodyWith(Enum.HumanoidRigType.R15, "LowerTorso", Vector3.one, Vector3.zero)
		expect(AvatarGeometry.punchOrigin(model, humanoid, FORWARD)).toBeNil()
		model:Destroy()
	end)
end)

-- The heights Roblox allows for an avatar are 4 to 10 studs, and a player can still make theirs 10% shorter or 5%
-- taller. These are the shortest, a short, the standard, a tall ordinary, and the tallest one.
local HEIGHTS = { 3.6, 4.7, 5.46, 7, 10.5 }

-- A standard Roblox avatar stretched to `height` studs, standing with its feet at `feet`, facing `direction`.
local function avatarOf(height: number, feet: Vector3, direction: Vector3): (Model, Humanoid)
	local model =
		Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	assert(humanoid ~= nil and root ~= nil and root:IsA("BasePart"), "it has a body")
	for _, thing in model:GetDescendants() do
		if thing:IsA("JointInstance") or thing:IsA("Constraint") then
			thing:Destroy()
		end
	end
	local scale = height / 5.46
	local from = root.CFrame * CFrame.new(0, -AvatarGeometry.legHeight(root, humanoid), 0)
	local to = CFrame.lookAt(feet, feet + direction)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local place = from:ToObjectSpace(part.CFrame)
			part.Size *= scale
			part.CFrame = to * (place.Rotation + place.Position * scale)
		end
	end
	humanoid.HipHeight *= scale
	return model, humanoid
end

describe("avatars of every size Roblox allows", function()
	it("can all hit each other on flat ground", function()
		local missed: { string } = {}
		for _, puncherHeight in HEIGHTS do
			for _, victimHeight in HEIGHTS do
				local puncher, puncherHumanoid = avatarOf(puncherHeight, Vector3.zero, FORWARD)
				local victim, victimHumanoid = avatarOf(victimHeight, FORWARD * 9, -FORWARD)
				local held = heldBy(puncher, puncherHumanoid)
				local contact = AdaptiveHitboxes.firstContact(
					held,
					PunchRules.glovePosition(held, FORWARD, Config.glove.reach),
					{ AdaptiveHitboxes.capture(victim, victimHumanoid) },
					Config.glove.hitRadius + Config.glove.bodyContactTolerance
				)
				if contact == nil then
					table.insert(missed, `{puncherHeight} studs tall misses {victimHeight}`)
				end
				puncher:Destroy()
				victim:Destroy()
			end
		end
		expect(missed).toEqual({})
	end)

	it("can all hit the pops of Punch-a-Pop", function()
		for _, height in HEIGHTS do
			local puncher, humanoid = avatarOf(height, Vector3.zero, FORWARD)
			local held = heldBy(puncher, humanoid)
			local target = FORWARD * 8 + Vector3.yAxis * Config.glove.standardMiddle
			local out = PunchRules.glovePosition(held, FORWARD, Config.glove.reach)
			expect(PunchRules.hits(held, out, target, Config.glove)).toBe(true)
			puncher:Destroy()
		end
	end)

	it("hold the glove in front of their chest, and only the tall ones lower than that", function()
		for _, height in HEIGHTS do
			local puncher, humanoid = avatarOf(height, Vector3.new(0, 20, 0), FORWARD)
			local chest = AvatarGeometry.chest(puncher, humanoid)
			assert(chest ~= nil, "it has a chest")
			local own = chest.Position.Y + chest.Size.Y * Config.glove.heldChestShare
			local held = heldBy(puncher, humanoid)
			expect(held.Y).toBeCloseTo(math.min(own, 20 + Config.glove.heldMostHeight), 3)
			if height <= 5.46 then
				expect(held.Y).toBeCloseTo(own, 3)
			end
			puncher:Destroy()
		end
	end)
end)

describe("AvatarGeometry.hipHeight", function()
	it("counts the 2-stud legs of an R6 body, which Roblox gives no hip height", function()
		local humanoid = Instance.new("Humanoid")
		humanoid.RigType = Enum.HumanoidRigType.R6
		humanoid.HipHeight = 0
		expect(AvatarGeometry.hipHeight(humanoid)).toBe(2)
		humanoid.RigType = Enum.HumanoidRigType.R15
		humanoid.HipHeight = 2.5
		expect(AvatarGeometry.hipHeight(humanoid)).toBe(2.5)
		local root = Instance.new("Part")
		root.Size = Vector3.new(2, 2, 1)
		expect(AvatarGeometry.legHeight(root, humanoid)).toBe(3.5)
	end)
end)
