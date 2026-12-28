--!strict

-- The lobby's plants: palm trees, tufts of broad leaves, and red hibiscus flowers. They stand along the edge of the
-- island, where nobody plays; the leaves of the palms hang over it above everyone's head.
local Shapes = require(script.Parent.Shapes)

local Plants = {}

export type Plants = {
	-- A palm tree with its foot at `foot`. Its trunk bends the way `lean` points, and ends that far to the side. Its
	-- leaves are `size` times as long as usual.
	palm: (parent: Instance, foot: Vector3, height: number, lean: Vector3, turn: number, size: number) -> (),
	-- A tuft of leaves, `size` times as big as usual, with a red flower at each of these places, from the middle of the
	-- tuft at its usual size.
	tuft: (parent: Instance, foot: Vector3, size: number, turn: number, flowers: { Vector3 }) -> (),
}

local UP = Vector3.yAxis

-- The shape of a leaf of a palm and of a tuft: how wide it is to either side of its rib at each of these steps from its
-- stem to its tip, as a part of its length. (Tufts are small and there are many, so theirs have fewer faces.)
local PALM_WIDTHS = { 0.03, 0.14, 0.2, 0.215, 0.185, 0.12, 0 }
local TUFT_WIDTHS = { 0.04, 0.17, 0.21, 0.13, 0 }
-- How far the edges of a leaf hang down from its rib, as a part of its width.
local LEAF_FOLD = 0.34
-- Every stretch of a leaf ends a little narrower than the next one starts, which leaves small cuts in its edge.
local LEAF_CUT = 0.86
local LEAF_THICKNESS = 0.14

-- A palm tree: its trunk is this many rings, this wide at the foot and at the top; its leaves are this long. (In studs.)
local TRUNK_RINGS = 7
local TRUNK_WIDTH = NumberRange.new(1.05, 1.6)
local PALM_LEAF = 8
-- A leaf of a tuft.
local TUFT_LEAF = 3

-- A leaf from the middle of the world to the north, `length` long. It starts at an angle of `from` degrees up and bends to
-- `to` degrees at its tip. Waits while Roblox works it out.
local function leaf(
	widths: { number },
	length: number,
	from: number,
	to: number,
	left: Color3,
	right: Color3
): PartOperation
	local steps = #widths - 1
	local rib: { Vector3 } = { Vector3.zero }
	for index = 1, steps do
		local angle = math.rad(from + (to - from) * ((index - 0.5) / steps))
		local along = Vector3.new(0, math.sin(angle), -math.cos(angle)) * (length / steps)
		rib[index + 1] = rib[index] + along
	end
	local pieces: { BasePart } = {}
	for _, side in { -1, 1 } do
		local color = if side < 0 then left else right
		local function edge(index: number, share: number): Vector3
			local width = widths[index] * length * share
			return rib[index] + Vector3.new(side * width, -width * LEAF_FOLD, 0)
		end
		for index = 1, steps do
			local a, b = rib[index], rib[index + 1]
			local c, d = edge(index + 1, if index < steps - 1 then LEAF_CUT else 1), edge(index, 1)
			Shapes.facet(pieces, a, b, c, -UP, LEAF_THICKNESS, color)
			Shapes.facet(pieces, a, c, d, -UP, LEAF_THICKNESS, color)
		end
	end
	for index = 1, steps - 1 do
		local thick = length * 0.034 * (1 - index / (steps + 2))
		table.insert(pieces, Shapes.beam(rib[index], rib[index + 1], thick, Shapes.LEAF_LIGHT:Lerp(Shapes.CREAM, 0.25)))
	end
	return Shapes.join("Leaf", pieces)
end

-- Leaves around a stem, joined into one shape. Each is turned (degrees), tilted up (degrees) and sized as told. Waits.
local function bunch(
	name: string,
	leaves: { PartOperation },
	places: { { turn: number, tilt: number, size: number } }
): PartOperation
	local pieces: { BasePart } = {}
	for index, place in places do
		local frame = CFrame.Angles(0, math.rad(place.turn), 0) * CFrame.Angles(math.rad(place.tilt), 0, 0)
		table.insert(pieces, Shapes.stamp(leaves[(index - 1) % #leaves + 1], frame, place.size))
	end
	return Shapes.join(name, pieces)
end

-- One red flower, looking the way `frame` looks up, about 1.5 studs wide.
local function flower(parent: Instance, frame: CFrame, size: number)
	for index = 1, 5 do
		local petal = frame * CFrame.Angles(0, math.rad(index * 72), 0) * CFrame.Angles(math.rad(24), 0, 0)
		Shapes.place(
			parent,
			"Petal",
			Shapes.oval(
				Vector3.new(0.66, 0.16, 0.82) * size,
				petal * CFrame.new(0, 0, -0.4 * size),
				Shapes.PETAL:Lerp(Shapes.ORANGE, if index % 2 == 0 then 0.1 else 0)
			)
		)
	end
	Shapes.place(
		parent,
		"FlowerHeart",
		Shapes.oval(Vector3.new(0.24, 0.5, 0.24) * size, frame * CFrame.new(0, 0.2 * size, 0), Shapes.GOLD)
	)
end

-- Works out the leaves once, to copy for every plant. Waits.
function Plants.prepare(): Plants
	local light = leaf(PALM_WIDTHS, PALM_LEAF, 30, -58, Shapes.LEAF_LIGHT, Shapes.LEAF)
	local dark = leaf(PALM_WIDTHS, PALM_LEAF, 34, -50, Shapes.LEAF, Shapes.LEAF_DARK:Lerp(Shapes.LEAF, 0.5))
	local crown = bunch("PalmLeaves", { light, dark }, {
		{ turn = 10, tilt = -4, size = 1 },
		{ turn = 66, tilt = 4, size = 0.94 },
		{ turn = 124, tilt = -6, size = 1 },
		{ turn = 178, tilt = 2, size = 0.96 },
		{ turn = 236, tilt = -5, size = 1.02 },
		{ turn = 300, tilt = 3, size = 0.95 },
		{ turn = 38, tilt = 34, size = 0.66 },
		{ turn = 208, tilt = 30, size = 0.62 },
	})
	local blade = leaf(TUFT_WIDTHS, TUFT_LEAF, 62, -12, Shapes.LEAF_LIGHT, Shapes.LEAF)
	local shade = leaf(TUFT_WIDTHS, TUFT_LEAF, 44, -34, Shapes.LEAF, Shapes.LEAF_DARK)
	local tuft = bunch("Tuft", { blade, shade }, {
		{ turn = 0, tilt = 8, size = 1 },
		{ turn = 32, tilt = 0, size = 0.86 },
		{ turn = 84, tilt = 6, size = 0.94 },
		{ turn = 126, tilt = -4, size = 0.9 },
		{ turn = 170, tilt = 8, size = 0.98 },
		{ turn = 214, tilt = 0, size = 0.84 },
		{ turn = 258, tilt = 6, size = 0.96 },
		{ turn = 306, tilt = -4, size = 0.88 },
		{ turn = 60, tilt = 26, size = 0.72 },
		{ turn = 236, tilt = 24, size = 0.7 },
	})

	return {
		palm = function(parent: Instance, foot: Vector3, height: number, lean: Vector3, turn: number, size: number)
			local tree = Instance.new("Model")
			tree.Name = "Palm"
			local rings: { BasePart } = {}
			local function at(share: number): Vector3
				return foot + UP * (height * share) + lean * share ^ 1.7
			end
			for index = 1, TRUNK_RINGS do
				local low, high = at((index - 1) / TRUNK_RINGS), at(index / TRUNK_RINGS)
				local share = (index - 1) / (TRUNK_RINGS - 1)
				local width = TRUNK_WIDTH.Max + (TRUNK_WIDTH.Min - TRUNK_WIDTH.Max) * share
				-- Each ring gets wider to its top, and its edge catches the light.
				table.insert(rings, Shapes.rod(low, low:Lerp(high, 0.6), width * 0.88, Shapes.TRUNK))
				table.insert(
					rings,
					Shapes.rod(
						low:Lerp(high, 0.45),
						low:Lerp(high, 0.98),
						width,
						Shapes.TRUNK:Lerp(Shapes.TRUNK_LIGHT, 0.5)
					)
				)
				table.insert(rings, Shapes.rod(low:Lerp(high, 0.8), high, width * 1.07, Shapes.TRUNK_LIGHT))
			end
			table.insert(rings, Shapes.disc(TRUNK_WIDTH.Max * 1.25, 0.5, foot + UP * 0.2, Shapes.TRUNK))
			local trunk = Shapes.join("Trunk", rings)
			Shapes.place(tree, "Trunk", trunk)
			local top = at(1)
			for index = 1, 3 do
				local angle = math.rad(turn + index * 120)
				local spot = top + Vector3.new(math.cos(angle) * 0.55, -0.35, math.sin(angle) * 0.55)
				Shapes.place(tree, "Coconut", Shapes.ball(0.85, spot, Shapes.WOOD_DARK:Lerp(Shapes.TRUNK, 0.4)))
			end
			local leaves = Shapes.stamp(crown, CFrame.new(top + UP * 0.1) * CFrame.Angles(0, math.rad(turn), 0), size)
			Shapes.place(tree, "PalmLeaves", leaves)
			Shapes.fadesInTheWay(trunk, leaves)
			tree.Parent = parent
		end,
		tuft = function(parent: Instance, foot: Vector3, size: number, turn: number, flowers: { Vector3 })
			local frame = CFrame.new(foot) * CFrame.Angles(0, math.rad(turn), 0)
			Shapes.place(parent, "Tuft", Shapes.stamp(tuft, frame, size))
			for _, spot in flowers do
				-- It leans out of the tuft, toward the side it is on.
				local out = Vector3.new(spot.X, 0, spot.Z)
				local top = foot + spot * size
				local up = (UP * 1.1 + (if out.Magnitude > 0 then out.Unit else Vector3.zAxis)).Unit
				local back = up:Cross(Vector3.xAxis).Unit
				flower(parent, CFrame.fromMatrix(top, back:Cross(up) * -1, up), size)
			end
		end,
	}
end

return Plants
