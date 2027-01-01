--!strict

-- How the bodies are put in the knockout replay, as plain geometry, so it can be tested.
--
-- A recording is put right first. A limp body is many loose parts, and Roblox sends each of them to a screen by itself, so
-- now and then an arm or a whole chest is left behind for a moment: every part is put back at its joint. And a body moves
-- over a screen in uneven steps: its path is made even. In a match nobody sees either of them, but in slow motion everyone
-- would.
--
-- Then the player who was hit gets some swing. In a match a body flies off as stiff as it stood, because every part of it
-- is thrown just as hard. In the film it leans back while it flies, and its arms, legs and head stay behind a little,
-- towards the puncher.
local ReplayPose = {}

-- One part (its number) hangs on another one, at this point of that one and this point of itself, both seen from the middle
-- of the part they are on.
export type Link = { part: number, parent: number, at: Vector3, from: Vector3 }

-- Which way a body flies (flat, one stud), how far it leans back (radians), and how far its limbs stay behind (0 to 1).
export type Swing = { way: Vector3, lean: number, trail: number }

-- How far the parts of a body stay behind at most, in degrees: `swing` in whatever way the body flies, and `flex` more
-- when they face the puncher (less when it was in the back: an elbow or a knee only bends one way). `side`: 1 is a right
-- arm, -1 a left one; an arm does not go through the body. A part that is not here goes along with what it hangs on.
type Bend = { swing: number, flex: number, side: number? }
local BENDS: { [string]: Bend } = {
	Head = { swing = -22, flex = 0 },
	LowerTorso = { swing = 10, flex = 0 },
	LeftUpperArm = { swing = 62, flex = 0, side = -1 },
	LeftLowerArm = { swing = 62, flex = 20, side = -1 },
	LeftHand = { swing = 62, flex = 30, side = -1 },
	RightUpperArm = { swing = 78, flex = 0, side = 1 },
	RightLowerArm = { swing = 78, flex = 12, side = 1 },
	RightHand = { swing = 78, flex = 20, side = 1 },
	LeftUpperLeg = { swing = 48, flex = 0 },
	LeftLowerLeg = { swing = 48, flex = -20 },
	LeftFoot = { swing = 48, flex = -26 },
	RightUpperLeg = { swing = 30, flex = 0 },
	RightLowerLeg = { swing = 30, flex = -26 },
	RightFoot = { swing = 30, flex = -34 },
	-- (The bodies of the older kind, with one part for each arm and leg.)
	["Left Arm"] = { swing = 66, flex = 0, side = -1 },
	["Right Arm"] = { swing = 80, flex = 0, side = 1 },
	["Left Leg"] = { swing = 44, flex = 0 },
	["Right Leg"] = { swing = 26, flex = 0 },
}

-- These hold two parts together at one point.
local HINGES = { "BallSocketConstraint", "AnimationConstraint", "RigidConstraint", "HingeConstraint" }

-- Finds how the parts of a body hang on each other, from its root part outwards, so that every part comes after the one it
-- hangs on. `root` is the number of the root part.
function ReplayPose.links(body: Instance, parts: { BasePart }, root: number): { Link }
	local numbers: { [Instance]: number } = {}
	for index, part in parts do
		numbers[part] = index
	end
	-- Every joint, from both of its sides.
	local joints: { [number]: { Link } } = {}
	local function add(one: Instance?, other: Instance?, atOne: Vector3, atOther: Vector3)
		local first: number? = if one ~= nil then numbers[one] else nil
		local second: number? = if other ~= nil then numbers[other] else nil
		if first == nil or second == nil or first == second then
			return
		end
		local ofFirst, ofSecond = joints[first] or {}, joints[second] or {}
		joints[first], joints[second] = ofFirst, ofSecond
		table.insert(ofFirst, { part = second, parent = first, at = atOne, from = atOther })
		table.insert(ofSecond, { part = first, parent = second, at = atOther, from = atOne })
	end
	-- (An attachment can be in another attachment.)
	local function onPart(attachment: Attachment?): (BasePart?, Vector3)
		local part = if attachment ~= nil then attachment:FindFirstAncestorWhichIsA("BasePart") else nil
		if attachment == nil or part == nil then
			return nil, Vector3.zero
		end
		return part, part.CFrame:PointToObjectSpace(attachment.WorldPosition)
	end
	for _, item in body:GetDescendants() do
		if item:IsA("JointInstance") then
			add(item.Part0, item.Part1, item.C0.Position, item.C1.Position)
		elseif item:IsA("WeldConstraint") then
			local one: BasePart?, other: BasePart? = item.Part0, item.Part1
			if one ~= nil and other ~= nil then
				add(one, other, one.CFrame:PointToObjectSpace(other.Position), Vector3.zero)
			end
		elseif item:IsA("Constraint") and table.find(HINGES, item.ClassName) ~= nil then
			local one, atOne = onPart(item.Attachment0)
			local other, atOther = onPart(item.Attachment1)
			add(one, other, atOne, atOther)
		end
	end

	local links: { Link } = {}
	local reached: { [number]: boolean } = { [root] = true }
	local queue = { root }
	local next = 1
	while next <= #queue do
		local hanging: { Link } = joints[queue[next]] or {}
		for _, link in hanging do
			if not reached[link.part] then
				reached[link.part] = true
				table.insert(links, link)
				table.insert(queue, link.part)
			end
		end
		next += 1
	end
	-- (What hangs on nothing stays where it is, seen from the root.)
	for index, part in parts do
		if not reached[index] then
			local at = parts[root].CFrame:PointToObjectSpace(part.Position)
			table.insert(links, { part = index, parent = root, at = at, from = Vector3.zero })
		end
	end
	return links
end

-- Makes the path of a body even: each point becomes what a straight line through the points around it says, up to
-- `seconds` before and after. `moments` are when it was at each point, and the hit was at 0: a point before it has no say
-- in the ones after it, or the other way round, so the hit stays as sudden as it was, and where it was.
function ReplayPose.smooth(moments: { number }, points: { Vector3 }, seconds: number): { Vector3 }
	local even: { Vector3 } = table.create(#points)
	for index, at in moments do
		if at == 0 then
			even[index] = points[index]
			continue
		end
		local weight, times, timesTwice = 0, 0, 0
		local places, placesTimes = Vector3.zero, Vector3.zero
		for other, moment in moments do
			local since = moment - at
			local apart = math.abs(since) / seconds
			if apart < 1 and moment * at >= 0 then
				local counts = (1 - apart ^ 3) ^ 3
				weight += counts
				times += counts * since
				timesTwice += counts * since * since
				places += points[other] * counts
				placesTimes += points[other] * (counts * since)
			end
		end
		local spread = weight * timesTwice - times * times
		even[index] = if spread > 1e-9
			then (places * timesTwice - placesTimes * times) / spread
			else places / math.max(weight, 1e-9)
	end
	return even
end

-- Which bend every part has: its own, or that of what it hangs on (a hat goes with the head).
function ReplayPose.bends(names: { string }, links: { Link }): { [number]: Bend }
	local bends: { [number]: Bend } = {}
	for index, name in names do
		bends[index] = BENDS[name]
	end
	for _, link in links do
		if bends[link.part] == nil then
			bends[link.part] = bends[link.parent]
		end
	end
	return bends
end

-- Puts a body together: every part turned as in `places`, at its joint, with the root part at `at`. With a `swing`, it
-- leans back and its limbs stay behind too (only as far as it is upright: a body that lies down already does not).
function ReplayPose.place(
	places: { CFrame },
	links: { Link },
	root: number,
	at: Vector3,
	swing: Swing?,
	bends: { [number]: Bend }?
): { CFrame }
	local body = places[root]
	local upright = math.clamp(body.UpVector.Y, 0, 1)
	-- Whether they face the puncher (1) or have their back to them (-1), and how far their right arm is on that side.
	local facing, right = 0, 0
	-- (Around this line, what is up goes along with the flight, and what hangs down goes towards the puncher.)
	local axis = Vector3.yAxis
	if swing ~= nil then
		facing, right = -body.LookVector:Dot(swing.way), -body.RightVector:Dot(swing.way)
		axis = axis:Cross(swing.way)
	end
	local function turned(index: number): CFrame
		local rotation = places[index].Rotation
		if swing == nil then
			return rotation
		end
		local angle = swing.lean
		local bend: Bend? = if bends ~= nil then bends[index] else nil
		if bend ~= nil then
			local share = if bend.side ~= nil then math.clamp(math.abs(facing) + right * bend.side, 0, 1) else 1
			angle += math.rad((bend.swing + bend.flex * facing) * share) * swing.trail
		end
		return CFrame.fromAxisAngle(axis, angle * upright) * rotation
	end

	local placed = table.clone(places)
	placed[root] = turned(root) + at
	for _, link in links do
		local rotation = turned(link.part)
		local joint = placed[link.parent] * link.at
		placed[link.part] = rotation + (joint - rotation * link.from)
	end
	return placed
end

return ReplayPose
