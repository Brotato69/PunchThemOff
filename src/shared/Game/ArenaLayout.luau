--!strict

-- The shape of the octagon arena, worked out as plain numbers so it can be tested without building anything.
--
-- The platform is a regular octagon made of concentric rings of tiles. Ring 1 is the outermost band, the last ring is
-- the octagon in the middle (cut into 8 wedges, one per side). Every tile sits on one side of the octagon, so a tile is
-- named by its ring and side, like "R1S3". The tiles are built from Roblox parts: a band tile is a block with a wedge on
-- each end (a trapezoid), a middle tile is just the two wedges (a triangle). Everything here is relative to the middle of
-- the platform, with Y = 0 at the middle of the tiles' thickness.
local ArenaLayout = {}

-- 22.5 degrees: half the angle each side of an octagon covers, seen from the middle.
local HALF_SIDE_ANGLE = math.rad(22.5)
local SIDES = 8

-- How many sides the octagon has, so every ring has this many tiles.
ArenaLayout.SIDES = SIDES

export type PieceKind = "Block" | "Wedge"

export type Piece = {
	kind: PieceKind,
	cframe: CFrame,
	size: Vector3,
}

export type Tile = {
	id: string,
	-- 1 is the outermost ring.
	ring: number,
	-- 1 to 8, going round the octagon. Side 1 faces +X.
	side: number,
	-- The middle of the tile's top, as seen from above (Y = 0).
	center: Vector3,
	pieces: { Piece },
}

export type StartSpot = {
	-- 1 to 8, the side of the octagon it is on.
	index: number,
	-- Where a character stands, on top of the platform (Y = 0 here; add the top of the platform).
	position: Vector3,
	-- Facing the middle of the platform.
	cframe: CFrame,
}

export type Shape = {
	across: number,
	rings: number,
	thickness: number,
}

function ArenaLayout.tileId(ring: number, side: number): string
	return `R{ring}S{side}`
end

-- Which way side `side` faces (out from the middle), and the direction along that side.
function ArenaLayout.sideAxes(side: number): (Vector3, Vector3)
	local angle = (side - 1) * (2 * math.pi / SIDES)
	local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local along = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	return out, along
end

-- How far from the middle the inner and outer edge of a ring are, measured straight out to the middle of a side.
function ArenaLayout.ringBounds(shape: Shape, ring: number): (number, number)
	local apothem = shape.across / 2
	local inner = apothem * (shape.rings - ring) / shape.rings
	local outer = apothem * (shape.rings - ring + 1) / shape.rings
	return inner, outer
end

local function buildTile(shape: Shape, ring: number, side: number): Tile
	local out, along = ArenaLayout.sideAxes(side)
	local inner, outer = ArenaLayout.ringBounds(shape, ring)
	local depth = outer - inner
	-- Half the length of the tile's inner and outer edge.
	local innerHalf = inner * math.tan(HALF_SIDE_ANGLE)
	local outerHalf = outer * math.tan(HALF_SIDE_ANGLE)
	local slant = outerHalf - innerHalf

	local pieces: { Piece } = {}
	if innerHalf > 0.01 then
		table.insert(pieces, {
			kind = "Block",
			cframe = CFrame.fromMatrix(out * (inner + outer) / 2, along, Vector3.yAxis),
			size = Vector3.new(2 * innerHalf, shape.thickness, depth),
		})
	end
	-- A wedge at each end of the tile fills the slanted corner. A Roblox wedge is a right triangle seen from its side
	-- (local Y and Z), so it is laid on its side: its thickness (local X) points up or down.
	for _, direction in { 1, -1 } do
		local y = along * direction
		local z = out
		local x = y:Cross(z)
		local position = out * (outer - depth / 2) + y * (innerHalf + slant / 2)
		table.insert(pieces, {
			kind = "Wedge",
			cframe = CFrame.fromMatrix(position, x, y, z),
			size = Vector3.new(shape.thickness, slant, depth),
		})
	end

	-- The middle of a band tile is halfway across it; the middle of a wedge-shaped middle tile is a third of the way out.
	local centerDistance = if innerHalf > 0.01 then (inner + outer) / 2 else outer * 2 / 3
	return {
		id = ArenaLayout.tileId(ring, side),
		ring = ring,
		side = side,
		center = out * centerDistance,
		pieces = pieces,
	}
end

-- Every tile of the arena.
function ArenaLayout.tiles(shape: Shape): { Tile }
	local tiles: { Tile } = {}
	for ring = 1, shape.rings do
		for side = 1, SIDES do
			table.insert(tiles, buildTile(shape, ring, side))
		end
	end
	return tiles
end

-- The start spots: one in the middle of every side, `inset` studs in from the edge, facing the middle.
function ArenaLayout.startSpots(shape: Shape, inset: number): { StartSpot }
	local spots: { StartSpot } = {}
	for side = 1, SIDES do
		local out = ArenaLayout.sideAxes(side)
		local position = out * (shape.across / 2 - inset)
		table.insert(spots, {
			index = side,
			position = position,
			cframe = CFrame.lookAt(position, Vector3.zero),
		})
	end
	return spots
end

-- Which start spots to use for this many players (by index, 1 to `spotCount`): spread as far apart as possible. Two
-- players stand opposite each other. `turn` rotates the whole pattern, so matches don't always use the same spots.
function ArenaLayout.spotsFor(playerCount: number, spotCount: number, turn: number?): { number }
	local count = math.clamp(playerCount, 0, spotCount)
	local offset = turn or 0
	local picked: { number } = {}
	for i = 0, count - 1 do
		local index = (math.floor(i * spotCount / count + 0.5) + offset) % spotCount
		table.insert(picked, index + 1)
	end
	return picked
end

-- Whether a point (seen from above, relative to the middle) is on the octagon.
function ArenaLayout.isInside(shape: Shape, point: Vector3): boolean
	local flat = Vector3.new(point.X, 0, point.Z)
	for side = 1, SIDES do
		local out = ArenaLayout.sideAxes(side)
		if flat:Dot(out) > shape.across / 2 then
			return false
		end
	end
	return true
end

return ArenaLayout
