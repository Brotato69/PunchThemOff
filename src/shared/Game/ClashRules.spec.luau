--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClashRules = require(script.Parent.ClashRules)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The clash numbers these tests are written for (the rest as in the game).
local GLOVE: Config.GloveSettings = table.clone(Config.glove)
GLOVE.clashHopDistance = 2.5
GLOVE.clashHopHeight = 1.5
GLOVE.clashHopSeconds = 0.35

local EFFECTS: Config.EffectSettings = table.clone(Config.effects)
EFFECTS.clashArmsUpDegrees = 195
EFFECTS.clashArmsOutDegrees = 20
EFFECTS.clashPoseInSeconds = 0.06
EFFECTS.clashPoseOutSeconds = 0.15

local DOWN = Vector3.new(0, -1, 0)

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 1e-3
end

-- Where an arm that hangs down points once its shoulder joint, sitting on the upper body as `jointFrame`, is turned by
-- `transform`, seen from the upper body.
local function armWith(jointFrame: CFrame, transform: CFrame): Vector3
	local turn = jointFrame.Rotation * transform * jointFrame.Rotation:Inverse()
	return turn:VectorToWorldSpace(DOWN)
end

describe("ClashRules.awayFrom", function()
	it("hops straight away from where the gloves met, along the ground", function()
		local away = ClashRules.awayFrom(Vector3.new(5, 3, 0), Vector3.new(0, 10, 0), Vector3.new(-1, 0, 0))
		expect(near(away, Vector3.new(1, 0, 0))).toBe(true)
		local diagonal = ClashRules.awayFrom(Vector3.new(3, 0, 4), Vector3.zero, Vector3.new(0, 0, -1))
		expect(near(diagonal, Vector3.new(0.6, 0, 0.8))).toBe(true)
	end)

	it("hops backwards from the way the player faces when they stand right on that spot", function()
		local away = ClashRules.awayFrom(Vector3.new(2, 3, 2), Vector3.new(2, 8, 2), Vector3.new(0, 0, -1))
		expect(near(away, Vector3.new(0, 0, 1))).toBe(true)
		expect(near(ClashRules.awayFrom(Vector3.zero, Vector3.zero, Vector3.yAxis), Vector3.zAxis)).toBe(true)
	end)
end)

describe("ClashRules.hopPosition", function()
	local start, away = Vector3.new(10, 3, -4), Vector3.new(1, 0, 0)

	it("starts where the player stood and ends 2.5 studs back, as high as it started", function()
		expect(near(ClashRules.hopPosition(start, away, 0, GLOVE), start)).toBe(true)
		expect(near(ClashRules.hopPosition(start, away, 0.35, GLOVE), start + Vector3.new(2.5, 0, 0))).toBe(true)
		expect(near(ClashRules.hopPosition(start, away, 2, GLOVE), start + Vector3.new(2.5, 0, 0))).toBe(true)
		expect(near(ClashRules.hopPosition(start, away, -1, GLOVE), start)).toBe(true)
	end)

	it("is 1.5 studs up halfway through", function()
		local middle = ClashRules.hopPosition(start, away, 0.175, GLOVE)
		expect(near(middle, start + Vector3.new(1.25, 1.5, 0))).toBe(true)
	end)

	it("is still moving away and coming down as it ends, so a hop off the edge falls on", function()
		local velocity = ClashRules.hopEndVelocity(away, GLOVE)
		expect(velocity.X).toBeCloseTo(2.5 / 0.35, 3)
		expect(velocity.Y).toBeCloseTo(-4 * 1.5 / 0.35, 3)
		expect(velocity.Z).toBeCloseTo(0, 5)
		-- It is how fast the hop moves at its very end.
		local before = ClashRules.hopPosition(start, away, 0.349, GLOVE)
		local after = ClashRules.hopPosition(start, away, 0.35, GLOVE)
		expect(((after - before) / 0.001 - velocity).Magnitude < 0.2).toBe(true)
	end)
end)

describe("ClashRules.poseWeight", function()
	it("brings the pose in quickly while hopping, and no further than all of it", function()
		expect(ClashRules.poseWeight(0, 0.03, true, EFFECTS)).toBeCloseTo(0.5, 5)
		expect(ClashRules.poseWeight(0.5, 0.03, true, EFFECTS)).toBeCloseTo(1, 5)
		expect(ClashRules.poseWeight(1, 0.03, true, EFFECTS)).toBe(1)
	end)

	it("takes it away a little slower after landing, and no further than none of it", function()
		expect(ClashRules.poseWeight(1, 0.075, false, EFFECTS)).toBeCloseTo(0.5, 5)
		expect(ClashRules.poseWeight(0.5, 0.075, false, EFFECTS)).toBeCloseTo(0, 5)
		expect(ClashRules.poseWeight(0, 0.075, false, EFFECTS)).toBe(0)
	end)

	it("snaps when the times are 0", function()
		local snappy = table.clone(EFFECTS)
		snappy.clashPoseInSeconds = 0
		snappy.clashPoseOutSeconds = 0
		expect(ClashRules.poseWeight(0, 0.01, true, snappy)).toBe(1)
		expect(ClashRules.poseWeight(1, 0.01, false, snappy)).toBe(0)
	end)
end)

describe("ClashRules arms-up pose", function()
	it("raises the arms above the head, a little back and out to their sides", function()
		local right = armWith(CFrame.identity, ClashRules.armsUpTransform(CFrame.identity, "Right", EFFECTS, 1))
		local left = armWith(CFrame.identity, ClashRules.armsUpTransform(CFrame.identity, "Left", EFFECTS, 1))
		for _, arm in { right, left } do
			-- Up (+Y), and a little back (+Z is behind the body).
			expect(arm.Y > 0.85).toBe(true)
			expect(arm.Z > 0.15).toBe(true)
		end
		-- The right arm leans out to the right (+X), the left one to the left.
		expect(right.X > 0.2).toBe(true)
		expect(left.X < -0.2).toBe(true)
	end)

	it("turns the arm the same way on every kind of body, however its shoulder joint is turned", function()
		local wanted = armWith(CFrame.identity, ClashRules.armsUpTransform(CFrame.identity, "Right", EFFECTS, 1))
		-- An R6 body's right shoulder: out at the side and turned a quarter round.
		local r6 = CFrame.new(1, 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0)
		expect(near(armWith(r6, ClashRules.armsUpTransform(r6, "Right", EFFECTS, 1)), wanted)).toBe(true)
		local tilted = CFrame.new(1.5, 0.6, 0.1) * CFrame.Angles(0.2, -0.4, 0.3)
		expect(near(armWith(tilted, ClashRules.armsUpTransform(tilted, "Right", EFFECTS, 1)), wanted)).toBe(true)
	end)

	it("leaves the arm where the animation has it with none of the pose", function()
		local animated = CFrame.Angles(0.3, 0.2, 0.1)
		expect(ClashRules.blendArm(animated, CFrame.identity, "Right", 0, EFFECTS)).toBe(animated)
	end)

	it("shows the whole pose at full weight, whatever the animation does", function()
		local full = ClashRules.armsUpTransform(CFrame.identity, "Right", EFFECTS, 1)
		local blended = ClashRules.blendArm(CFrame.Angles(0.3, 0.2, 0.1), CFrame.identity, "Right", 1, EFFECTS)
		expect(blended:FuzzyEq(full, 1e-4)).toBe(true)
	end)

	it("swings the arm up over the front, not round the back", function()
		-- Halfway in, the arm points ahead (-Z) of the body.
		local halfway =
			armWith(CFrame.identity, ClashRules.blendArm(CFrame.identity, CFrame.identity, "Right", 0.5, EFFECTS))
		expect(halfway.Z < -0.9).toBe(true)
		-- And all the way, it rises steadily.
		local lastHeight = -1
		for step = 1, 10 do
			local arm = armWith(
				CFrame.identity,
				ClashRules.blendArm(CFrame.identity, CFrame.identity, "Right", step / 10, EFFECTS)
			)
			if step <= 9 then
				expect(arm.Y > lastHeight).toBe(true)
			end
			lastHeight = arm.Y
		end
	end)
end)
