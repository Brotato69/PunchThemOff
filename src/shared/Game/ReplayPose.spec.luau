--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ReplayPose = require(script.Parent.ReplayPose)

local afterEach = JestGlobals.afterEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local made: { Instance } = {}

local function partOf(body: Model, name: string, at: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Parent = body
	return part
end

-- A standing body that looks along -Z, with its middle at the origin: a root, a chest, a head with a hat, an arm on its
-- right and one leg, held together in every way an avatar can be.
local function newBody(): (Model, { BasePart })
	local body = Instance.new("Model")
	table.insert(made, body)
	local hat = partOf(body, "Handle", Vector3.new(0, 2.4, 0), Vector3.new(1, 0.5, 1))
	local arm = partOf(body, "RightUpperArm", Vector3.new(1.5, 0, 0), Vector3.new(1, 2, 1))
	local root = partOf(body, "HumanoidRootPart", Vector3.zero, Vector3.new(2, 2, 1))
	local chest = partOf(body, "UpperTorso", Vector3.zero, Vector3.new(2, 2, 1))
	local head = partOf(body, "Head", Vector3.new(0, 1.6, 0), Vector3.new(1, 1, 1))
	local leg = partOf(body, "LeftUpperLeg", Vector3.new(-0.5, -2, 0), Vector3.new(1, 2, 1))
	local loose = partOf(body, "Badge", Vector3.new(0.5, 0.5, -0.6), Vector3.new(0.2, 0.2, 0.2))

	local waist = Instance.new("Motor6D")
	waist.Part0, waist.Part1 = root, chest
	waist.Parent = chest
	local neck = Instance.new("Motor6D")
	neck.Part0, neck.Part1 = chest, head
	neck.C0, neck.C1 = CFrame.new(0, 1, 0), CFrame.new(0, -0.6, 0)
	neck.Parent = head
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hat, head
	weld.Parent = hat
	-- (Newer avatars have attachments inside attachments.)
	local function attach(part: BasePart, at: Vector3): Attachment
		local outer = Instance.new("Attachment")
		outer.Position = at
		outer.Parent = part
		local inner = Instance.new("Attachment")
		inner.Parent = outer
		return inner
	end
	local shoulder = Instance.new("BallSocketConstraint")
	shoulder.Attachment0, shoulder.Attachment1 =
		attach(chest, Vector3.new(1.5, 0.8, 0)), attach(arm, Vector3.new(0, 0.8, 0))
	shoulder.Parent = arm
	local hip = Instance.new("AnimationConstraint")
	hip.Attachment0, hip.Attachment1 = attach(chest, Vector3.new(-0.5, -1, 0)), attach(leg, Vector3.new(0, 1, 0))
	hip.Parent = leg
	return body, { hat, arm, root, chest, head, leg, loose } :: { BasePart }
end

local ROOT = 3

local function placesOf(parts: { BasePart }): { CFrame }
	local places: { CFrame } = {}
	for index, part in parts do
		places[index] = part.CFrame
	end
	return places
end

local function namesOf(parts: { BasePart }): { string }
	local names: { string } = {}
	for index, part in parts do
		names[index] = part.Name
	end
	return names
end

-- How far the two sides of the joints are apart, at most.
local function widestGap(places: { CFrame }, links: { ReplayPose.Link }): number
	local widest = 0
	for _, link in links do
		widest = math.max(widest, (places[link.parent] * link.at - places[link.part] * link.from).Magnitude)
	end
	return widest
end

afterEach(function()
	for _, item in made do
		item:Destroy()
	end
	table.clear(made)
end)

describe("ReplayPose.links", function()
	it("finds every kind of joint, from the root outwards", function()
		local body, parts = newBody()
		local links = ReplayPose.links(body, parts, ROOT)
		expect(#links).toBe(#parts - 1)
		local known: { [number]: boolean } = { [ROOT] = true }
		for _, link in links do
			expect(known[link.parent]).toBe(true)
			known[link.part] = true
		end
		expect(widestGap(placesOf(parts), links) < 1e-3).toBe(true)
	end)
end)

describe("ReplayPose.place", function()
	it("leaves a whole body as it is", function()
		local body, parts = newBody()
		local places = placesOf(parts)
		local placed = ReplayPose.place(places, ReplayPose.links(body, parts, ROOT), ROOT, Vector3.zero)
		for index, place in places do
			expect((placed[index].Position - place.Position).Magnitude < 1e-3).toBe(true)
		end
	end)

	it("puts a chest that was left behind back in its place, and everything that hangs on it", function()
		local body, parts = newBody()
		local links = ReplayPose.links(body, parts, ROOT)
		local places = placesOf(parts)
		places[4] = CFrame.new(-17, 10, 0) * CFrame.Angles(0.3, 0, 0)
		places[5] += Vector3.new(-3, 1, 0)
		local placed = ReplayPose.place(places, links, ROOT, Vector3.new(5, 0, 0))
		expect(widestGap(placed, links) < 1e-3).toBe(true)
		expect((placed[ROOT].Position - Vector3.new(5, 0, 0)).Magnitude < 1e-3).toBe(true)
		expect((placed[4].Position - Vector3.new(5, 0, 0)).Magnitude < 1e-3).toBe(true)
		-- (It is still turned as it was.)
		expect(math.abs(placed[4].LookVector:Dot(places[4].LookVector) - 1) < 1e-4).toBe(true)
	end)

	it("leans back along the flight, with the limbs behind, still in one piece", function()
		local body, parts = newBody()
		local links = ReplayPose.links(body, parts, ROOT)
		local bends = ReplayPose.bends(namesOf(parts), links)
		-- (They look along -Z, at the puncher, and fly along +Z.)
		local swing = { way = Vector3.zAxis, lean = math.rad(40), trail = 1 }
		local placed = ReplayPose.place(placesOf(parts), links, ROOT, Vector3.zero, swing, bends)
		expect(widestGap(placed, links) < 1e-3).toBe(true)
		-- The head goes along, the hands and feet are on the puncher's side.
		expect(placed[5].Position.Z > 0.5).toBe(true)
		expect((placed[2] * Vector3.new(0, -1, 0)).Z < -0.8).toBe(true)
		expect((placed[6] * Vector3.new(0, -1, 0)).Z < -1.5).toBe(true)
		-- The hat stays on the head.
		expect(math.abs((placed[1].Position - placed[5].Position).Magnitude - 0.8) < 1e-3).toBe(true)
	end)

	it("does not swing an arm through the body", function()
		local body, parts = newBody()
		local links = ReplayPose.links(body, parts, ROOT)
		local bends = ReplayPose.bends(namesOf(parts), links)
		-- (Hit from their left side: they fly to their right, and the right arm stays where it is.)
		local swing = { way = Vector3.xAxis, lean = 0, trail = 1 }
		local placed = ReplayPose.place(placesOf(parts), links, ROOT, Vector3.zero, swing, bends)
		expect((placed[2].Position - parts[2].Position).Magnitude < 1e-3).toBe(true)
	end)

	it("does not press a body into the floor that lies on it already", function()
		local body, parts = newBody()
		local links = ReplayPose.links(body, parts, ROOT)
		local lying = CFrame.Angles(math.pi / 2, 0, 0)
		local places: { CFrame } = {}
		for index, place in placesOf(parts) do
			places[index] = lying * place
		end
		local swing = { way = Vector3.zAxis, lean = math.rad(60), trail = 1 }
		local bends = ReplayPose.bends(namesOf(parts), links)
		local placed = ReplayPose.place(places, links, ROOT, Vector3.zero, swing, bends)
		for index, place in places do
			expect((placed[index].Position - place.Position).Magnitude < 1e-3).toBe(true)
		end
	end)
end)

describe("ReplayPose.smooth", function()
	-- A fall at 80 studs a second after a hit at 0, seen in steps that are up to a stud off.
	local moments: { number } = {}
	local points: { Vector3 } = {}
	local function truth(moment: number): Vector3
		local flown = math.max(moment, 0)
		return Vector3.new(80 * flown, 28 * flown - 98 * flown * flown, 0)
	end
	for index = -12, 36 do
		local moment = index / 60
		table.insert(moments, moment)
		local off = if moment > 0 then math.sin(index * 2.4) else 0
		table.insert(points, truth(moment) + Vector3.new(off, 0, 0))
	end

	it("takes the unevenness out", function()
		local even = ReplayPose.smooth(moments, points, 0.09)
		local worst = 0
		for index, moment in moments do
			-- (At the last few there is less to go by.)
			if moment < 0.5 then
				worst = math.max(worst, (even[index] - truth(moment)).Magnitude)
			end
		end
		expect(worst < 0.5).toBe(true)
	end)

	it("keeps the hit sudden", function()
		local even = ReplayPose.smooth(moments, points, 0.09)
		for index, moment in moments do
			if moment < 0 then
				expect(even[index].Magnitude < 1e-3).toBe(true)
			end
		end
	end)

	it("copes with a single point", function()
		local even = ReplayPose.smooth({ 0 }, { Vector3.one }, 0.09)
		expect((even[1] - Vector3.one).Magnitude < 1e-6).toBe(true)
	end)
end)
