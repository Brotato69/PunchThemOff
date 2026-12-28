--!strict

-- What the lobby's artwork is made of: its colours, and functions that make plain Roblox parts and cut and join them
-- into the shapes a part cannot have by itself. No pictures or models from outside are used.
--
-- Everything made here is only for looks. It is anchored, nothing bumps into it, no punch, click or camera notices it,
-- and it can never be stood on: the island's real floor is Lobby's.
local CollectionService = game:GetService("CollectionService")
local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyLayout = require(ReplicatedStorage.Shared.Game.LobbyLayout)

local Shapes = {}

-- The colours of the owner's concept picture (docs/codex/reference/Glove-Bay-Lobby-Concept.png).
Shapes.SAND = Color3.fromRGB(255, 186, 130)
Shapes.STONE_LIGHT = Color3.fromRGB(232, 180, 128)
Shapes.STONE = Color3.fromRGB(202, 154, 110)
Shapes.STONE_WET = Color3.fromRGB(122, 96, 72)
Shapes.FIELD = Color3.fromRGB(4, 180, 184)
Shapes.WHITE = Color3.fromRGB(255, 255, 255)
Shapes.CREAM = Color3.fromRGB(255, 244, 220)
Shapes.WOOD_LIGHT = Color3.fromRGB(172, 116, 70)
Shapes.WOOD = Color3.fromRGB(138, 88, 52)
Shapes.WOOD_DARK = Color3.fromRGB(94, 58, 34)
Shapes.ROPE = Color3.fromRGB(196, 158, 108)
Shapes.TRUNK_LIGHT = Color3.fromRGB(198, 128, 66)
Shapes.TRUNK = Color3.fromRGB(160, 96, 46)
Shapes.LEAF_LIGHT = Color3.fromRGB(122, 192, 38)
Shapes.LEAF = Color3.fromRGB(82, 162, 32)
Shapes.LEAF_DARK = Color3.fromRGB(36, 118, 40)
Shapes.RED = Color3.fromRGB(228, 40, 40)
Shapes.PETAL = Color3.fromRGB(226, 34, 44)
Shapes.GOLD = Color3.fromRGB(255, 196, 28)
Shapes.ORANGE = Color3.fromRGB(255, 136, 20)
Shapes.TEAL = Color3.fromRGB(16, 172, 180)
Shapes.SLATE = Color3.fromRGB(38, 46, 52)
Shapes.INK = Color3.fromRGB(24, 20, 22)
Shapes.STONE_GRAY = Color3.fromRGB(150, 150, 152)

local SMOOTH = Enum.Material.SmoothPlastic
local SPECK = 0.02
-- A cylinder lies along its X axis: this turns one upright.
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- Makes a part nothing but a picture.
function Shapes.harmless(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

local function make(shape: Enum.PartType, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material or SMOOTH
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	Shapes.harmless(part)
	return part
end

-- A block.
function Shapes.block(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	return make(Enum.PartType.Block, size, frame, color, material)
end

-- A block with a sloping top: as high as `size` at its back, down to nothing at its front.
function Shapes.wedge(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	return make(Enum.PartType.Wedge, size, frame, color, material)
end

-- An upright cylinder (or a flat disc) around `middle`.
function Shapes.disc(diameter: number, height: number, middle: Vector3, color: Color3, material: Enum.Material?): Part
	return make(
		Enum.PartType.Cylinder,
		Vector3.new(height, diameter, diameter),
		CFrame.new(middle) * UPRIGHT,
		color,
		material
	)
end

-- A round bar from one point to another.
function Shapes.rod(from: Vector3, to: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local along = to - from
	return make(
		Enum.PartType.Cylinder,
		Vector3.new(along.Magnitude, diameter, diameter),
		CFrame.lookAt((from + to) / 2, to, if math.abs(along.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
			* CFrame.Angles(0, math.rad(90), 0),
		color,
		material
	)
end

-- A square bar from one point to another.
function Shapes.beam(from: Vector3, to: Vector3, width: number, color: Color3, material: Enum.Material?): Part
	local along = to - from
	return make(
		Enum.PartType.Block,
		Vector3.new(width, width, along.Magnitude),
		CFrame.lookAt((from + to) / 2, to, if math.abs(along.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis),
		color,
		material
	)
end

-- A ball.
function Shapes.ball(diameter: number, middle: Vector3, color: Color3, material: Enum.Material?): Part
	return make(Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(middle), color, material)
end

-- An egg shape as wide, high and long as `size`. (A ball part is always round, so this one is a block that is drawn as
-- a stretched ball. It cannot be joined with other parts.)
function Shapes.oval(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local part = make(Enum.PartType.Block, size, frame, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Adds a flat triangle to `list`, `thickness` thick (half to either side), as the two wedges it takes to make one.
function Shapes.triangle(
	list: { BasePart },
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material?
)
	if (b - a):Cross(c - a).Magnitude < 1e-3 then
		return
	end
	-- The longest side goes opposite `a`, so the line from `a` straight onto it splits the triangle in two.
	local ab, ac, bc = b - a, c - a, c - b
	if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
		a, c = c, a
	elseif ac.Magnitude > bc.Magnitude then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local function wedge(length: number, frame: CFrame)
		if length > 0.02 then
			table.insert(
				list,
				make(Enum.PartType.Wedge, Vector3.new(thickness, height, length), frame, color, material)
			)
		end
	end
	wedge(math.abs(ab:Dot(back)), CFrame.fromMatrix((a + b) / 2, right, up, back))
	wedge(math.abs(ac:Dot(back)), CFrame.fromMatrix((a + c) / 2, -right, up, -back))
end

-- A flat four-sided face (corners in order), as two triangles.
function Shapes.quad(
	list: { BasePart },
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material?
)
	Shapes.triangle(list, a, b, c, thickness, color, material)
	Shapes.triangle(list, a, c, d, thickness, color, material)
end

-- One side of a rounded or folded shape, seen from outside: a triangle whose thickness goes in, the way `inside` points.
function Shapes.facet(
	list: { BasePart },
	a: Vector3,
	b: Vector3,
	c: Vector3,
	inside: Vector3,
	thickness: number,
	color: Color3
)
	local through = (b - a):Cross(c - a)
	if through.Magnitude < 1e-3 then
		return
	end
	local shift = through.Unit * (if through:Dot(inside) < 0 then -thickness / 2 else thickness / 2)
	Shapes.triangle(list, a + shift, b + shift, c + shift, thickness, color)
end

local JOINING = {
	-- (Nothing ever touches these shapes, so the simplest outline will do.)
	CollisionFidelity = Enum.CollisionFidelity.Box,
	RenderFidelity = Enum.RenderFidelity.Automatic,
	SplitApart = false,
}

-- (Every face of such a shape looks flat. Roblox can make faces look like one round surface, SmoothingAngle, but it
-- only lets Studio's own tools set that, not a running game.)
local function finish(name: string, results: { any }, material: Enum.Material?): PartOperation
	local shape: PartOperation? = results[1]
	assert(shape ~= nil, `{name} came out empty`)
	shape.Name = name
	shape.Material = material or SMOOTH
	Shapes.harmless(shape)
	return shape
end

-- Joins parts into one shape, which keeps their colours. Waits while Roblox works it out.
function Shapes.join(name: string, pieces: { BasePart }): PartOperation
	local first = pieces[1]
	-- A joined shape stands the way its first part does. That is a speck inside the first piece here, which stands
	-- upright, so the box around the shape is as small as it can be.
	local speck = Shapes.block(Vector3.one * SPECK, CFrame.new(first.Position), first.Color, first.Material)
	return finish(name, GeometryService:UnionAsync(speck, pieces, JOINING), first.Material)
end

-- Cuts parts out of another one. Waits while Roblox works it out.
function Shapes.cut(name: string, from: BasePart, away: { BasePart }): PartOperation
	return finish(name, GeometryService:SubtractAsync(from, away, JOINING), from.Material)
end

-- Marks something big: it turns see-through on the screen of a player whose view it blocks (see SeeThrough).
function Shapes.fadesInTheWay(...: Instance)
	for _, thing in { ... } do
		CollectionService:AddTag(thing, LobbyLayout.SEE_THROUGH_TAG)
	end
end

-- Gives parts a name and puts them in `parent`.
function Shapes.place(parent: Instance, name: string, ...: BasePart)
	for _, part in { ... } do
		part.Name = name
		part.Parent = parent
	end
end

-- A copy of a shape that was made around the middle of the world: it stands in `frame` as the first one does in the
-- world, `scale` times as big.
function Shapes.stamp(shape: PartOperation, frame: CFrame, scale: number?): PartOperation
	local copy = shape:Clone()
	local times = scale or 1
	copy.Size = shape.Size * times
	copy.CFrame = frame * CFrame.new(shape.Position * times) * shape.CFrame.Rotation
	return copy
end

return Shapes
