--!strict

-- Where a body can be hit: its real body parts, as the avatar is (the owner's decision of 23 Dec 2026). Players keep the
-- size, shape and proportions they chose, so a small avatar is a little harder to hit and a large one a little easier.
-- Only the head, torso, arms and legs count: hats, hair, wings, tools and the invisible HumanoidRootPart never take a
-- hit, and neither does a body part that is fully see-through.
--
-- A glove counts as the ball of its fist (the spring, cuff and thumb are only looks), swept along the stretch it moved
-- in one step of the server, so a fast glove cannot jump over a thin arm between two steps. Plain geometry on boxes, so
-- it can be tested; the server's PositionHistory keeps the boxes of the last moment.
local PunchRules = require(script.Parent.PunchRules)

local AdaptiveHitboxes = {}

-- One body part: where it is (and which way it is turned), and how big it is.
export type Box = { frame: CFrame, size: Vector3 }
-- Every body part of one body at one moment, and a ball around all of them (its middle and radius): a glove that stays
-- outside that ball touches none of them, which saves looking at every part of everyone all the time.
export type Snapshot = { boxes: { Box }, middle: Vector3, radius: number }

-- The body parts that count, for both kinds of Roblox avatar.
local R6_PARTS: { string } = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local R15_PARTS: { string } = {
	"Head",
	"UpperTorso",
	"LowerTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

-- How many steps the search for the exact moment of contact takes (each halves what is left: 18 is far finer than a
-- stud's thousandth).
local CONTACT_STEPS = 18

-- A snapshot of a body with these body parts.
function AdaptiveHitboxes.snapshot(boxes: { Box }): Snapshot
	local middle = Vector3.zero
	for _, box in boxes do
		middle += box.frame.Position / #boxes
	end
	local radius = 0
	for _, box in boxes do
		radius = math.max(radius, (box.frame.Position - middle).Magnitude + box.size.Magnitude / 2)
	end
	return { boxes = boxes, middle = middle, radius = radius }
end

-- The body parts of `character` as they are now. Only parts directly in the character count, by their Roblox names:
-- anything inside an accessory or a tool is never one of them.
function AdaptiveHitboxes.capture(character: Model, humanoid: Humanoid): Snapshot
	local names: { string } = if humanoid.RigType == Enum.HumanoidRigType.R6 then R6_PARTS else R15_PARTS
	local boxes: { Box } = {}
	for _, name in names do
		local part = character:FindFirstChild(name)
		if part ~= nil and part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(boxes, { frame = part.CFrame, size = part.Size })
		end
	end
	return AdaptiveHitboxes.snapshot(boxes)
end

-- The point of a box (centred on 0, 0, 0, reaching `half` each way) nearest to `point`, in the box's own space.
local function nearestOnBox(point: Vector3, half: Vector3): Vector3
	return Vector3.new(
		math.clamp(point.X, -half.X, half.X),
		math.clamp(point.Y, -half.Y, half.Y),
		math.clamp(point.Z, -half.Z, half.Z)
	)
end

-- When a ball of `radius` moving from `from` to `to` first touches `box`. Returns the point of the box it touches and
-- how far along the stretch that happens (0 at `from`, 1 at `to`), or nil if it never does. It is the box itself that
-- counts, not a box made bigger by the radius, so a glove passing a corner of the body at a distance misses.
--
-- (How: in the box's own space, the squared distance from the ball's middle to the box only ever falls and then rises
-- along the stretch. It is a simple curve between the moments the middle crosses one of the box's faces, so the lowest
-- point of each piece is found exactly, and the first moment the distance is down to the radius is then searched for
-- by halving.)
function AdaptiveHitboxes.sweptContact(from: Vector3, to: Vector3, box: Box, radius: number): (Vector3?, number?)
	local half = box.size / 2
	-- Quick check first: a box this far from the stretch cannot be touched at all.
	if PunchRules.distanceToStretch(box.frame.Position, from, to) > half.Magnitude + radius then
		return nil, nil
	end
	local start = box.frame:PointToObjectSpace(from)
	local move = box.frame:PointToObjectSpace(to) - start
	local reach = radius * radius
	local function distanceAt(t: number): number
		local point = start + move * t
		local gap = point - nearestOnBox(point, half)
		return gap:Dot(gap)
	end
	local function contactAt(t: number): Vector3
		return box.frame:PointToWorldSpace(nearestOnBox(start + move * t, half))
	end
	if distanceAt(0) <= reach then
		return contactAt(0), 0
	end

	-- The moments the ball's middle crosses a face of the box, in order.
	local begins = { start.X, start.Y, start.Z }
	local speeds = { move.X, move.Y, move.Z }
	local bounds = { half.X, half.Y, half.Z }
	local moments = { 0, 1 }
	for axis = 1, 3 do
		local speed = speeds[axis]
		if math.abs(speed) > 1e-9 then
			for _, side in { -1, 1 } do
				local t = (side * bounds[axis] - begins[axis]) / speed
				if t > 0 and t < 1 then
					table.insert(moments, t)
				end
			end
		end
	end
	table.sort(moments)

	for index = 1, #moments - 1 do
		local first, last = moments[index], moments[index + 1]
		-- Between two crossings, the distance is a sum of squares along the axes the middle is outside the box on.
		local middle = (first + last) / 2
		local square, linear = 0, 0
		for axis = 1, 3 do
			local position = begins[axis] + speeds[axis] * middle
			local bound = bounds[axis]
			if position < -bound or position > bound then
				local face = if position < -bound then -bound else bound
				square += speeds[axis] * speeds[axis]
				linear += speeds[axis] * (begins[axis] - face)
			end
		end
		local lowest = if square > 1e-12 then math.clamp(-linear / square, first, last) else first
		if distanceAt(lowest) <= reach then
			if distanceAt(first) <= reach then
				return contactAt(first), first
			end
			-- The ball is out of reach at `first` and touches at `lowest`: find the moment in between.
			local apart, touching = first, lowest
			for _ = 1, CONTACT_STEPS do
				local t = (apart + touching) / 2
				if distanceAt(t) <= reach then
					touching = t
				else
					apart = t
				end
			end
			return contactAt(touching), touching
		end
	end
	return nil, nil
end

-- Where a ball of `radius` moving from `from` to `to` first touches a body, given the body's snapshots from newest to
-- oldest (the newest is where it is now; older ones make up for lag). The newest snapshot it touches decides, at the
-- first of its parts the ball reaches. Nil if it touches none.
function AdaptiveHitboxes.firstContact(from: Vector3, to: Vector3, snapshots: { Snapshot }, radius: number): Vector3?
	for _, snapshot in snapshots do
		if PunchRules.distanceToStretch(snapshot.middle, from, to) > snapshot.radius + radius then
			continue
		end
		local best: Vector3? = nil
		local soonest = math.huge
		for _, box in snapshot.boxes do
			local point, t = AdaptiveHitboxes.sweptContact(from, to, box, radius)
			if point ~= nil and t ~= nil and t < soonest then
				best, soonest = point, t
			end
		end
		if best ~= nil then
			return best
		end
	end
	return nil
end

return AdaptiveHitboxes
