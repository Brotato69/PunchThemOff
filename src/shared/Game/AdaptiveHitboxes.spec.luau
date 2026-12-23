--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(script.Parent.AdaptiveHitboxes)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function box(at: Vector3, size: Vector3): AdaptiveHitboxes.Box
	return { frame = CFrame.new(at), size = size }
end

-- How far a ball at `point` is from a box, worked out the slow and simple way.
local function gapTo(point: Vector3, target: AdaptiveHitboxes.Box): number
	local inside = target.frame:PointToObjectSpace(point)
	local half = target.size / 2
	local x = math.max(math.abs(inside.X) - half.X, 0)
	local y = math.max(math.abs(inside.Y) - half.Y, 0)
	local z = math.max(math.abs(inside.Z) - half.Z, 0)
	return math.sqrt(x * x + y * y + z * z)
end

describe("AdaptiveHitboxes.sweptContact", function()
	it("touches a body part in its way, on the side it comes from", function()
		-- A chest 1 stud deep, 6 studs ahead: its front is 5.5 studs away, and the ball reaches 1 stud ahead of itself.
		local chest = box(Vector3.new(0, 0, -6), Vector3.new(2, 2, 1))
		local point, t = AdaptiveHitboxes.sweptContact(Vector3.zero, Vector3.new(0, 0, -10), chest, 1)
		assert(point ~= nil and t ~= nil, "it touches")
		expect(point.Z).toBeCloseTo(-5.5, 3)
		expect(t).toBeCloseTo(0.45, 3)
	end)

	it("stops short of a body part just out of reach", function()
		local chest = box(Vector3.new(0, 0, -6), Vector3.new(2, 2, 1))
		expect((AdaptiveHitboxes.sweptContact(Vector3.zero, Vector3.new(0, 0, -4.4), chest, 1))).toBeNil()
		expect((AdaptiveHitboxes.sweptContact(Vector3.zero, Vector3.new(0, 0, -4.6), chest, 1))).never.toBeNil()
	end)

	it("passes over a small body, and hits a tall one in the same place", function()
		local from, to = Vector3.new(0, 3.7, 0), Vector3.new(0, 3.7, -8)
		local small = box(Vector3.new(0, 1.2, -4), Vector3.new(1, 2.4, 1))
		local tall = box(Vector3.new(0, 2.5, -4), Vector3.new(2, 5, 1))
		expect((AdaptiveHitboxes.sweptContact(from, to, small, 1.15))).toBeNil()
		expect((AdaptiveHitboxes.sweptContact(from, to, tall, 1.15))).never.toBeNil()
	end)

	it("cannot jump over a thin arm in one fast step", function()
		local arm = box(Vector3.new(0, 0, -4), Vector3.new(0.2, 2, 0.2))
		local point = AdaptiveHitboxes.sweptContact(Vector3.zero, Vector3.new(0, 0, -8), arm, 0.1)
		assert(point ~= nil, "it touches")
		expect(point.Z).toBeCloseTo(-3.9, 3)
	end)

	it("misses the empty corner next to a body part", function()
		local cube = box(Vector3.zero, Vector3.new(2, 2, 2))
		-- 0.8 studs outside the cube both sideways and upwards: 1.13 studs from its edge.
		expect((AdaptiveHitboxes.sweptContact(Vector3.new(1.8, 1.8, -3), Vector3.new(1.8, 1.8, 3), cube, 1))).toBeNil()
		-- 0.8 studs outside it sideways only.
		expect((AdaptiveHitboxes.sweptContact(Vector3.new(1.8, 0, -3), Vector3.new(1.8, 0, 3), cube, 1))).never.toBeNil()
	end)

	it("follows the way a body part is turned", function()
		-- A long thin arm along X, turned to point up.
		local arm = { frame = CFrame.Angles(0, 0, math.rad(90)), size = Vector3.new(4, 0.2, 0.2) }
		expect((AdaptiveHitboxes.sweptContact(Vector3.new(0, 1.5, -4), Vector3.new(0, 1.5, 4), arm, 0.25))).never.toBeNil()
		expect((AdaptiveHitboxes.sweptContact(Vector3.new(1.5, 0, -4), Vector3.new(1.5, 0, 4), arm, 0.25))).toBeNil()
	end)

	it("touches at once when it starts against the body part, even without moving", function()
		local cube = box(Vector3.zero, Vector3.new(2, 2, 2))
		local point, t = AdaptiveHitboxes.sweptContact(Vector3.new(0, 0, 1.5), Vector3.new(0, 0, 1.5), cube, 1)
		assert(point ~= nil, "it touches")
		expect(t).toBe(0)
		expect(point.Z).toBeCloseTo(1, 6)
		-- And from inside it.
		local _, inside = AdaptiveHitboxes.sweptContact(Vector3.zero, Vector3.new(0, 0, -5), cube, 1)
		expect(inside).toBe(0)
	end)

	it("agrees with checking every little step along the way, for all kinds of boxes and directions", function()
		local random = Random.new(20261223)
		local function around(most: number): Vector3
			return Vector3.new(
				random:NextNumber(-most, most),
				random:NextNumber(-most, most),
				random:NextNumber(-most, most)
			)
		end
		local steps = 200
		local touched, missed = 0, 0
		for case = 1, 300 do
			local turned = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), random:NextNumber(0, 6))
			local size = Vector3.new(random:NextNumber(0.2, 4), random:NextNumber(0.2, 4), random:NextNumber(0.2, 4))
			local target = { frame = CFrame.new(around(2)) * turned, size = size }
			local from, to = around(6), around(6)
			local radius = random:NextNumber(0.2, 1.5)

			local firstTouch: number? = nil
			local nearest = math.huge
			for step = 0, steps do
				local gap = gapTo(from:Lerp(to, step / steps), target)
				nearest = math.min(nearest, gap)
				if gap <= radius then
					firstTouch = step / steps
					break
				end
			end

			local point, t = AdaptiveHitboxes.sweptContact(from, to, target, radius)
			if firstTouch ~= nil then
				touched += 1
				assert(point ~= nil and t ~= nil, `case {case}: the little steps touch, the sweep does not`)
				-- The sweep finds the exact moment, at most one little step before.
				expect(t <= firstTouch + 1e-3).toBe(true)
				expect(t >= firstTouch - 1 / steps - 1e-3).toBe(true)
				-- And the point is where the ball touches the box.
				expect(gapTo(point, target)).toBeCloseTo(0, 3)
			elseif nearest > radius + 0.1 then
				missed += 1
				assert(point == nil, `case {case}: the sweep touches, the little steps do not`)
			end
		end
		-- (Both kinds were tried plenty of times.)
		expect(touched > 50).toBe(true)
		expect(missed > 50).toBe(true)
	end)
end)

describe("AdaptiveHitboxes.firstContact", function()
	local from, to = Vector3.zero, Vector3.new(0, 0, -10)
	local near = box(Vector3.new(0, 0, -3), Vector3.one)
	local far = box(Vector3.new(0, 0, -8), Vector3.one)

	-- A body with these body parts, at one moment.
	local function parts(...: AdaptiveHitboxes.Box): AdaptiveHitboxes.Snapshot
		return AdaptiveHitboxes.snapshot({ ... })
	end

	it("touches the first body part in the way, whatever order they are listed in", function()
		local point = AdaptiveHitboxes.firstContact(from, to, { parts(far, near) }, 1)
		assert(point ~= nil, "it touches")
		expect(point.Z).toBeCloseTo(-2.5, 3)
	end)

	it("goes by where the body is now, before where it was a moment ago", function()
		local point = AdaptiveHitboxes.firstContact(from, to, { parts(far), parts(near) }, 1)
		assert(point ~= nil, "it touches")
		expect(point.Z).toBeCloseTo(-7.5, 3)
	end)

	it("still counts where the body was a moment ago", function()
		local elsewhere = box(Vector3.new(20, 0, 0), Vector3.one)
		local point = AdaptiveHitboxes.firstContact(from, to, { parts(elsewhere), parts(near) }, 1)
		expect(point).never.toBeNil()
	end)

	it("touches nothing without body parts: there is no invisible standard body", function()
		expect(AdaptiveHitboxes.firstContact(from, to, {}, 1)).toBeNil()
		expect(AdaptiveHitboxes.firstContact(from, to, { parts() }, 1)).toBeNil()
	end)

	it("finds a hand held far away from the rest of the body", function()
		-- (The quick check for bodies out of reach goes by all the parts, not only the body's middle.)
		local body, hand = box(Vector3.new(6, 0, -5), Vector3.new(2, 5, 1)), box(Vector3.new(0, 0, -5), Vector3.one)
		local point = AdaptiveHitboxes.firstContact(from, to, { parts(body, hand) }, 1)
		assert(point ~= nil, "it touches")
		expect(point.X).toBeCloseTo(0, 3)
	end)
end)

describe("AdaptiveHitboxes.capture", function()
	local function character(rig: Enum.HumanoidRigType): (Model, Humanoid)
		local model = Instance.new("Model")
		local humanoid = Instance.new("Humanoid")
		humanoid.RigType = rig
		humanoid.Parent = model
		return model, humanoid
	end
	local function addPart(name: string, parent: Instance, transparency: number?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(1, 2, 3)
		part.Transparency = transparency or 0
		part.Parent = parent
		return part
	end

	it("takes the real size and place of the visible body parts, and nothing else", function()
		local model, humanoid = character(Enum.HumanoidRigType.R15)
		local torso = addPart("UpperTorso", model)
		torso.CFrame = CFrame.new(7, 8, 9) * CFrame.Angles(0, 1, 0)
		-- A see-through head, the root part, and something that is no body part.
		addPart("Head", model, 1)
		addPart("HumanoidRootPart", model)
		addPart("Backpack", model)
		-- Parts with the right names inside an accessory or a tool.
		local accessory = Instance.new("Accessory")
		accessory.Parent = model
		addPart("LeftHand", accessory)
		local tool = Instance.new("Tool")
		tool.Parent = model
		addPart("RightHand", tool)

		local boxes = AdaptiveHitboxes.capture(model, humanoid).boxes
		expect(#boxes).toBe(1)
		expect(boxes[1].size).toEqual(torso.Size)
		expect(boxes[1].frame).toEqual(torso.CFrame)
		model:Destroy()
	end)

	it("knows the body parts of both kinds of avatar", function()
		local small, r6 = character(Enum.HumanoidRigType.R6)
		for _, name in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart" } do
			addPart(name, small)
		end
		expect(#AdaptiveHitboxes.capture(small, r6).boxes).toBe(6)
		small:Destroy()

		-- A real Roblox avatar with 15 body parts.
		local players = game:GetService("Players")
		local built =
			players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		local humanoid = built:FindFirstChildOfClass("Humanoid")
		assert(humanoid ~= nil, "the avatar has a Humanoid")
		expect(#AdaptiveHitboxes.capture(built, humanoid).boxes).toBe(15)
		built:Destroy()
	end)
end)
