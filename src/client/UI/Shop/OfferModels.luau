--!strict

-- The products on the shop's Robux tab as small 3D pictures: a pile of coins, a sack, a silver and a gold treasure chest
-- for the four coin bundles, and a coin with a lightning bolt for the coin boost. And the palm island beside the shop's
-- name. All built from plain parts, so no picture has to be uploaded.
local Studio = require(script.Parent.Studio)

local OfferModels = {}

local function rgb(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

local GOLD, DEEP = rgb(255, 200, 48), rgb(238, 160, 22)
local SILVER, WOOD, DARK = rgb(64, 59, 70), rgb(150, 62, 40), rgb(70, 30, 24)
local SACK, SACK_RIM, ROPE = rgb(158, 100, 58), rgb(120, 72, 40), rgb(240, 214, 160)
local BOLT = rgb(255, 226, 70)
local SAND, TRUNK = rgb(255, 214, 140), rgb(168, 116, 66)
local LEAF, LEAF_LIGHT = rgb(40, 160, 74), rgb(92, 200, 90)

-- A coin `wide` studs across: a gold disc with a deeper middle on both sides.
local function coin(parent: Instance, at: CFrame, wide: number)
	local flat = at * Studio.FLAT
	Studio.piece(parent, "Cylinder", Vector3.new(0.2, 1, 1) * wide, flat, GOLD)
	Studio.piece(parent, "Cylinder", Vector3.new(0.23, 0.72, 0.72) * wide, flat, DEEP)
end

-- Coins on top of each other, each a little beside the one below.
local function stack(parent: Instance, x: number, z: number, count: number, wide: number)
	for index = 1, count do
		local off = (index * 0.37 % 1 - 0.5) * 0.12 * wide
		coin(parent, CFrame.new(x + off, (index - 0.5) * 0.21 * wide, z - off * 0.6), wide)
	end
end

-- A coin standing on its edge, leaning back by `lean` degrees.
local function standing(parent: Instance, at: Vector3, wide: number, yaw: number, lean: number)
	local face = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(90 - lean), 0, 0)
	coin(parent, face, wide)
	if wide < 2 then
		Studio.piece(parent, "Ball", Vector3.one * 0.32 * wide, face * CFrame.new(0, 0.12 * wide, -0.06 * wide), GOLD)
		Studio.piece(parent, "Ball", Vector3.one * 0.16 * wide, face * CFrame.new(0.14 * wide, 0.15 * wide, 0), GOLD)
		Studio.piece(
			parent,
			"Block",
			Vector3.new(0.23, 0.1, 0.11) * wide,
			face * CFrame.new(0, 0.14 * wide, 0.14 * wide),
			GOLD
		)
	end
end

local function pile(view: Instance)
	stack(view, 0, -0.35, 6, 1.1)
	stack(view, -1.05, 0, 3, 1.1)
	stack(view, 1.05, 0.05, 4, 1.1)
	standing(view, Vector3.new(0.1, 0.56, 0.75), 1.15, 0, 14)
end

local function sack(view: Instance)
	Studio.piece(view, "Oval", Vector3.new(2.7, 2.1, 2.4), CFrame.new(0, 0.95, 0), SACK)
	Studio.piece(view, "Oval", Vector3.new(1.9, 1.6, 1.8), CFrame.new(0, 1.55, 0), SACK)
	Studio.piece(view, "Cylinder", Vector3.new(0.5, 1.45, 1.45), CFrame.new(0, 2.1, 0) * Studio.FLAT, SACK)
	Studio.piece(view, "Cylinder", Vector3.new(0.16, 1.75, 1.75), CFrame.new(0, 2.38, 0) * Studio.FLAT, SACK_RIM)
	for index = 1, 16 do
		local angle = index * math.pi / 8
		local at = CFrame.new(math.cos(angle) * 0.76, 1.95, math.sin(angle) * 0.76)
		Studio.piece(view, "Ball", Vector3.one * 0.3, at, ROPE)
	end
	local top: { Vector3 } = {
		Vector3.new(-0.32, 2.55, 0.2),
		Vector3.new(0.34, 2.58, 0.12),
		Vector3.new(0, 2.64, -0.3),
		Vector3.new(0.02, 2.78, 0.1),
	}
	for index, at in top do
		local lean = CFrame.Angles(math.rad(12 * (index % 3) - 8), 0, math.rad(18 * (index % 2) - 9))
		coin(view, CFrame.new(at) * lean, 0.85)
	end
	stack(view, -1.5, 0.75, 1, 0.9)
	stack(view, 1.5, 0.7, 2, 0.9)
	standing(view, Vector3.new(0, 1, 1.32), 0.95, 0, 12)
end

-- An open treasure chest with metal bands; a `rich` one is fuller and has coins around it.
local function chest(view: Instance, metal: Color3, rich: boolean)
	local wide, high, deep = 3, 1.25, 1.8
	local function part(shape: Studio.Shape, size: Vector3, at: CFrame, color: Color3)
		Studio.piece(view, shape, size, at, color)
	end
	part("Block", Vector3.new(wide, high, deep), CFrame.new(0, high / 2, 0), WOOD)
	part("Block", Vector3.new(wide * 0.86, 0.06, deep * 0.8), CFrame.new(0, high + 0.03, 0), DARK)
	for _, side in { -1, 1 } do
		local x = side * wide / 2 * 0.93
		part("Block", Vector3.new(0.3, high + 0.06, deep + 0.1), CFrame.new(x, high / 2, 0), metal)
	end
	part("Block", Vector3.new(wide + 0.1, 0.18, deep + 0.12), CFrame.new(0, high - 0.02, 0), metal)
	part("Block", Vector3.new(wide * 0.88, 0.1, deep * 0.82), CFrame.new(0, high + 0.05, 0), DARK)
	part("Block", Vector3.new(wide + 0.1, 0.16, deep + 0.12), CFrame.new(0, 0.08, 0), metal)
	-- The open lid: planks round half a circle, with a metal hoop at each end.
	local radius = deep / 2
	local planks = 7
	local hinge = CFrame.new(0, high + 0.05, -deep / 2) * CFrame.Angles(math.rad(-105), 0, 0)
	for index = 1, planks do
		local angle = math.pi * (index - 0.5) / planks
		local at = hinge
			* CFrame.new(0, math.sin(angle) * radius, radius - math.cos(angle) * radius)
			* CFrame.Angles(angle - math.pi / 2, 0, 0)
		local plank = math.pi * radius / planks + 0.06
		part("Block", Vector3.new(wide - 0.1, 0.12, plank), at, WOOD)
		for _, side in { -1, 1 } do
			local band = at * CFrame.new(side * wide / 2 * 0.93, 0, 0)
			part("Block", Vector3.new(0.3, 0.2, plank), band, metal)
		end
	end
	-- The lock.
	part("Block", Vector3.new(0.62, 0.7, 0.14), CFrame.new(0, high - 0.12, deep / 2 + 0.06), metal)
	local lock = CFrame.new(0, high - 0.12, deep / 2 + 0.15) * CFrame.Angles(0, math.rad(90), 0)
	part("Cylinder", Vector3.new(0.08, 0.4, 0.4), lock, DEEP)
	-- The heap of coins (the same one every time).
	local random = Random.new(7)
	for index = 1, if rich then 22 else 14 do
		local out = math.sqrt(random:NextNumber()) * 0.95
		local angle = random:NextNumber(0, 2 * math.pi)
		local x, z = math.cos(angle) * out * wide * 0.38, math.sin(angle) * out * deep * 0.34
		local y = high + 0.1 + (1 - out) * (if rich then 0.75 else 0.5) + index * 0.004
		local lean = CFrame.Angles(random:NextNumber(-0.35, 0.35), 0, random:NextNumber(-0.35, 0.35))
		coin(view, CFrame.new(x, y, z) * lean, 0.78)
	end
	if rich then
		stack(view, -1.95, 0.7, 2, 0.8)
		stack(view, 1.95, 0.75, 3, 0.8)
		stack(view, -1.2, 1.35, 1, 0.8)
		stack(view, 1.05, 1.4, 1, 0.8)
	end
end

-- The four coin bundles' pictures, smallest first.
local BUNDLES: { { build: (view: Instance) -> (), target: Vector3, distance: number, height: number, turn: number } } =
	{
		{ build = pile, target = Vector3.new(0, 0.62, 0), distance = 7.6, height = 3.6, turn = 0 },
		{ build = sack, target = Vector3.new(0, 1.35, 0), distance = 9.2, height = 3.2, turn = 0 },
		{
			build = function(view)
				chest(view, SILVER, false)
			end,
			target = Vector3.new(0, 1.2, 0),
			distance = 10.2,
			height = 4.4,
			turn = 18,
		},
		{
			build = function(view)
				chest(view, GOLD, true)
			end,
			target = Vector3.new(0, 1.2, 0),
			distance = 11,
			height = 4.6,
			turn = 18,
		},
	}

-- The picture of the `index`-th coin bundle, counted from the smallest (any after the fourth looks like the fourth).
function OfferModels.bundle(index: number): Instance
	local look = BUNDLES[math.clamp(index, 1, #BUNDLES)]
	local picture = Studio.new(25)
	look.build(picture.view)
	picture.aim(look.target, look.distance, look.height, look.turn)
	return picture.view
end

-- The coin boost: a coin standing up with a lightning bolt in front of it.
function OfferModels.boost(): Instance
	local picture = Studio.new(22)
	local view = picture.view
	standing(view, Vector3.new(-0.15, 1, 0), 2, 12, 6)
	for i = 1, 8 do
		Studio.piece(
			view,
			"Block",
			Vector3.new(0.095, 0.38, 0.13),
			CFrame.new(-0.15, 1, -0.25) * CFrame.Angles(0, 0, i * math.pi / 4) * CFrame.new(0, 1.22, 0),
			rgb(35, 226, 201)
		)
	end
	local bolt = CFrame.new(0.75, 1.05, 0.55) * CFrame.Angles(0, 0, math.rad(-12))
	local half = Vector3.new(0.24, 1.15, 0.72)
	local sideways = CFrame.Angles(0, math.rad(90), 0)
	Studio.piece(view, "Wedge", half, bolt * CFrame.new(-0.12, 0.5, 0) * sideways, BOLT)
	local lower = bolt * CFrame.new(0.12, -0.42, 0) * sideways * CFrame.Angles(math.rad(180), 0, 0)
	Studio.piece(view, "Wedge", half, lower, BOLT)
	picture.aim(Vector3.new(0.1, 1, 0), 7.4, 1.8, 0)
	return view
end

-- A little island with two palm trees.
function OfferModels.island(): Instance
	local picture = Studio.new(25)
	local view = picture.view
	Studio.piece(view, "Oval", Vector3.new(4.2, 1.1, 3.2), CFrame.new(0, 0, 0), SAND)
	local function tree(x: number, z: number, tall: number, lean: number)
		-- The trunk bends a little further with every piece.
		local joint = CFrame.new(x, 0.35, z)
		local length = tall / 5
		for index = 1, 5 do
			joint *= CFrame.Angles(0, 0, math.rad(-lean))
			local wide = 0.34 - index * 0.03
			local at = joint * CFrame.new(0, length / 2, 0) * Studio.FLAT
			Studio.piece(view, "Cylinder", Vector3.new(length + 0.08, wide, wide), at, TRUNK)
			joint *= CFrame.new(0, length, 0)
		end
		for index = 1, 7 do
			local round = CFrame.new(joint.Position) * CFrame.Angles(0, index * 2 * math.pi / 7, 0)
			local color = if index % 2 == 0 then LEAF else LEAF_LIGHT
			local inner = round * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.new(0, 0.08, -0.5)
			local outer = round * CFrame.new(0, 0.02, -1.05) * CFrame.Angles(math.rad(-48), 0, 0)
			Studio.piece(view, "Oval", Vector3.new(0.46, 0.14, 1.15), inner, color)
			Studio.piece(view, "Oval", Vector3.new(0.4, 0.12, 0.95), outer * CFrame.new(0, 0, -0.2), color)
		end
	end
	tree(-0.35, 0, 2.7, 4)
	tree(0.7, 0.2, 1.9, -7)
	picture.aim(Vector3.new(0.05, 1.55, 0), 10.4, 2.6, 0)
	return view
end

return OfferModels
