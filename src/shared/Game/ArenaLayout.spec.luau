--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(script.Parent.ArenaLayout)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local SHAPE: ArenaLayout.Shape = { across = 65, rings = 3, thickness = 2 }

-- The corners of a piece, seen from above. A wedge only covers three of its four corners, so the "missing" one is left
-- out (its local (+Y, -Z) corner; see ArenaLayout).
local function cornersOf(piece: ArenaLayout.Piece): { Vector3 }
	local half = piece.size / 2
	local corners: { Vector3 } = {}
	if piece.kind == "Block" then
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				table.insert(corners, piece.cframe:PointToWorldSpace(Vector3.new(x * half.X, 0, z * half.Z)))
			end
		end
	else
		for _, yz in { { -1, -1 }, { -1, 1 }, { 1, 1 } } do
			table.insert(corners, piece.cframe:PointToWorldSpace(Vector3.new(0, yz[1] * half.Y, yz[2] * half.Z)))
		end
	end
	return corners
end

local function areaOf(piece: ArenaLayout.Piece): number
	local flat = if piece.kind == "Block" then piece.size.X * piece.size.Z else piece.size.Y * piece.size.Z / 2
	return flat
end

describe("ArenaLayout.tiles", function()
	local tiles = ArenaLayout.tiles(SHAPE)

	it("makes 8 tiles per ring", function()
		expect(#tiles).toBe(24)
	end)

	it("gives every tile its own name", function()
		local seen: { [string]: boolean } = {}
		for _, tile in tiles do
			expect(seen[tile.id]).toBeNil()
			seen[tile.id] = true
		end
	end)

	it("keeps every corner of every tile on the octagon", function()
		for _, tile in tiles do
			for _, piece in tile.pieces do
				for _, corner in cornersOf(piece) do
					expect(ArenaLayout.isInside({ across = SHAPE.across + 0.01, rings = 3, thickness = 2 }, corner)).toBe(
						true
					)
				end
			end
		end
	end)

	it("lays every piece flat, as thick as a tile", function()
		for _, tile in tiles do
			for _, piece in tile.pieces do
				local up = if piece.kind == "Block" then piece.cframe.UpVector else piece.cframe.RightVector
				expect(math.abs(up.Y)).toBeCloseTo(1, 4)
				local thickness = if piece.kind == "Block" then piece.size.Y else piece.size.X
				expect(thickness).toBe(SHAPE.thickness)
			end
		end
	end)

	it("covers the whole octagon without overlaps", function()
		local covered = 0
		for _, tile in tiles do
			for _, piece in tile.pieces do
				covered += areaOf(piece)
			end
		end
		-- A regular octagon's area: 8 * apothem^2 * tan(22.5 degrees).
		local apothem = SHAPE.across / 2
		expect(covered).toBeCloseTo(8 * apothem * apothem * math.tan(math.rad(22.5)), 2)
	end)

	it("cuts the middle ring into wedges and the others into trapezoids", function()
		for _, tile in tiles do
			expect(#tile.pieces).toBe(if tile.ring == SHAPE.rings then 2 else 3)
		end
	end)
end)

describe("ArenaLayout.startSpots", function()
	local spots = ArenaLayout.startSpots(SHAPE, 4)

	it("puts one spot on each side, on the outer ring", function()
		expect(#spots).toBe(8)
		local outerInner = ArenaLayout.ringBounds(SHAPE, 1)
		for _, spot in spots do
			expect(spot.position.Magnitude).toBeCloseTo(SHAPE.across / 2 - 4, 4)
			expect(spot.position.Magnitude > outerInner).toBe(true)
		end
	end)

	it("faces every spot to the middle", function()
		for _, spot in spots do
			local toMiddle = -spot.position.Unit
			expect(spot.cframe.LookVector:Dot(toMiddle)).toBeCloseTo(1, 4)
		end
	end)
end)

describe("ArenaLayout.spotsFor", function()
	it("puts two players opposite each other", function()
		local picked = ArenaLayout.spotsFor(2, 8)
		expect(#picked).toBe(2)
		expect(math.abs(picked[1] - picked[2])).toBe(4)
	end)

	it("never gives two players the same spot", function()
		for count = 1, 8 do
			for turn = 0, 7 do
				local picked = ArenaLayout.spotsFor(count, 8, turn)
				expect(#picked).toBe(count)
				local seen: { [number]: boolean } = {}
				for _, index in picked do
					expect(index >= 1 and index <= 8).toBe(true)
					expect(seen[index]).toBeNil()
					seen[index] = true
				end
			end
		end
	end)

	it("spreads four players to every other side", function()
		expect(ArenaLayout.spotsFor(4, 8)).toEqual({ 1, 3, 5, 7 })
	end)

	it("never hands out more spots than there are", function()
		expect(#ArenaLayout.spotsFor(12, 8)).toBe(8)
		expect(#ArenaLayout.spotsFor(0, 8)).toBe(0)
	end)
end)
