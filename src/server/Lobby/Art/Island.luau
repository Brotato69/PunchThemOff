--!strict

-- How the lobby island itself looks: the sand on top, its rocky edge with foam where it meets the water, the turquoise
-- field of Punch-a-Pop with its white line and 24 deep holes in wooden rims, and the ring where players appear.
--
-- What players stand on is still the flat floor that Lobby builds, 64 by 44 studs; this is drawn over it. The sand
-- follows that floor to within half a stud, and rocks only stick out further down, so what looks like floor is floor.
-- The holes look deep, but the floor goes on over them: nobody falls in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Shapes = require(script.Parent.Shapes)

local Island = {}

local UP = Vector3.yAxis

-- How thick the drawn sand is, and how far its slabs stay inside the edge of the floor (the rocks have their own sand on
-- top), in studs.
local SAND_THICKNESS = 0.9
local SAND_INSET = 0.6

-- The rocks along the edge stand side by side: how wide they are, how far they are turned (degrees), how far the sand on
-- top of them goes past the edge of the floor, and how far out and down they slope from there. (All in studs.)
local ROCK_WIDTH = NumberRange.new(2.6, 5.2)
local ROCK_TURN = NumberRange.new(-9, 9)
local ROCK_REACH = NumberRange.new(-0.35, 0.4)
local SLOPE_OUT = NumberRange.new(0.25, 1.05)
local SLOPE_DOWN = NumberRange.new(0.5, 1.3)
-- How far in they go, where their wet lower part starts, and where they end (below the water), under the floor.
local ROCK_INWARD = 2.4
local WET_FROM = NumberRange.new(6.2, 7)
local ROCK_BOTTOM = 11
-- One rock this wide cuts each corner of the floor off, this far in from the corner.
local CORNER_WIDTH = 3
local CORNER_IN = 0.7
-- What the sand and the rocks look like up close: fine and a little uneven.
local GRAIN = Enum.Material.Plaster

-- Lower rocks in front of the others: how many on each side (the front, the right, the back and the left; most at the
-- front, where the overview looks from), how wide and high (their tops are this far under the floor), and how far they
-- stick out. Some have a smaller one leaning against them, which is this much lower and sticks out this much less.
local LEDGES = { 7, 4, 5, 4 }
local LEDGE_WIDTH = NumberRange.new(3, 6)
local LEDGE_DOWN = NumberRange.new(2.2, 5)
local LEDGE_OUT = NumberRange.new(1.7, 2.6)
-- How far in under the floor they go.
local LEDGE_INWARD = 1.5
local LEDGE_TURN = NumberRange.new(-12, 12)
local LEAN_SHARE = 0.6
local LEAN_WIDTH = NumberRange.new(1.8, 2.8)
local LEAN_DOWN = NumberRange.new(0.8, 1.6)
local LEAN_IN = 0.45

-- The foam: flat white discs in the water along the foot of the rocks, in two layers that overlap: how far apart they
-- are, how far out from the rocks, how wide, how high above the water, and how see-through.
local FOAM_THICKNESS = 0.08
type Foam = { name: string, step: number, out: NumberRange, width: NumberRange, height: number, transparency: number }
local FOAM: { Foam } = {
	{
		name = "Foam",
		step = 1.25,
		out = NumberRange.new(-0.1, 0.35),
		width = NumberRange.new(1, 1.9),
		height = 0.3,
		transparency = 0.15,
	},
	{
		name = "FoamEdge",
		step = 1.9,
		out = NumberRange.new(0.4, 1.3),
		width = NumberRange.new(1.8, 3),
		height = 0.2,
		transparency = 0.72,
	},
}

-- The field of Punch-a-Pop as it is painted, from the middle of the island: its two corners. (Playing starts a little
-- outside it: the whole left half counts, see LobbyActivityRules.)
local FIELD_MIN = Vector2.new(-30.7, -20)
local FIELD_MAX = Vector2.new(-1.3, 20.2)
local FIELD_THICKNESS = 0.9
-- The white line around it: how wide it is, and how far in from the edge of the field.
local LINE_WIDTH = 0.4
local LINE_INSET = 0.55
-- Paint lies this much above the floor, so it does not flicker through it.
local PAINT = 0.05

-- A hole: how wide it is, how wide the wooden rim around it is, how high that stands, and how deep the hole looks.
local HOLE = 4.1
local RIM = 5
local RIM_HEIGHT = 0.36
local HOLE_DEPTH = 1.7
local RIM_PLANKS = 18

-- The ring where players appear: how wide it is, how wide its band is, its arcs and the gaps between them, and how much
-- bigger than itself the glove in it is drawn.
local RING = 7.6
local RING_BAND = 0.5
local RING_ARCS = 5
local RING_GAP = 0.55
local RING_GLOVE = 1.75

-- The foot of a rock in the water: `frame` is in the middle of the edge of the floor it stands under, looking out over
-- the water; it is this wide, and sticks out this far.
export type Foot = { frame: CFrame, width: number, out: number, ledge: boolean }

local function between(random: Random, range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- One rock of the edge. `frame` is on the edge of the floor, looking out over the water.
local function rock(parent: Instance, frame: CFrame, width: number, random: Random): Foot
	local reach = between(random, ROCK_REACH)
	local out, down = between(random, SLOPE_OUT), between(random, SLOPE_DOWN)
	local wetFrom = between(random, WET_FROM)
	local shade = random:NextNumber()
	local stone = Shapes.STONE_LIGHT:Lerp(Shapes.STONE, shade)
	-- (A hair lower than the slabs of sand they meet, so the two never flicker.)
	local top = frame * CFrame.new(0, -0.002, 0)
	local function layer(name: string, from: number, to: number, front: number, color: Color3)
		Shapes.place(
			parent,
			name,
			Shapes.block(
				Vector3.new(width, to - from, ROCK_INWARD + front),
				top * CFrame.new(0, -(from + to) / 2, (ROCK_INWARD - front) / 2),
				color,
				GRAIN
			)
		)
	end
	layer("RockSand", 0, down, reach, Shapes.SAND)
	Shapes.place(
		parent,
		"RockSlope",
		Shapes.wedge(
			Vector3.new(width, down, out),
			top * CFrame.new(0, -down / 2, -reach - out / 2),
			Shapes.SAND:Lerp(Shapes.STONE_LIGHT, 0.6),
			GRAIN
		)
	)
	layer("Rock", down, wetFrom, reach + out, stone)
	layer("WetRock", wetFrom, ROCK_BOTTOM, reach + out + 0.04, stone:Lerp(Shapes.STONE_WET, 0.6))
	return { frame = frame, width = width, out = reach + out, ledge = false }
end

-- A lower rock in front of the others, its top edge cut off at an angle.
local function ledge(parent: Instance, frame: CFrame, width: number, down: number, out: number, random: Random): Foot
	local slope = random:NextNumber(0.3, 0.6)
	local stone = Shapes.STONE_LIGHT:Lerp(Shapes.STONE, random:NextNumber(0.3, 1))
	local function layer(name: string, from: number, to: number, front: number, color: Color3)
		Shapes.place(
			parent,
			name,
			Shapes.block(
				Vector3.new(width, to - from, LEDGE_INWARD + front),
				frame * CFrame.new(0, -(from + to) / 2, (LEDGE_INWARD - front) / 2),
				color,
				GRAIN
			)
		)
	end
	layer("LedgeTop", down, down + slope, out - slope, Shapes.SAND:Lerp(Shapes.STONE_LIGHT, 0.4))
	Shapes.place(
		parent,
		"LedgeSlope",
		Shapes.wedge(
			Vector3.new(width, slope, slope),
			frame * CFrame.new(0, -down - slope / 2, -out + slope / 2),
			Shapes.STONE_LIGHT,
			GRAIN
		)
	)
	layer("Ledge", down + slope, 6.6, out, stone)
	layer("WetLedge", 6.6, ROCK_BOTTOM, out + 0.04, stone:Lerp(Shapes.STONE_WET, 0.6))
	return { frame = frame, width = width, out = out, ledge = true }
end

-- The four sides of the floor: from where to where (going around it), and the way out over the water.
local function sidesOf(settings: Config.LobbySettings): { { from: Vector3, to: Vector3, out: Vector3 } }
	local x, z = settings.size.X / 2, settings.size.Y / 2
	local function corner(sideX: number, sideZ: number): Vector3
		return settings.center + Vector3.new(sideX * x, 0, sideZ * z)
	end
	return {
		{ from = corner(-1, 1), to = corner(1, 1), out = Vector3.zAxis },
		{ from = corner(1, 1), to = corner(1, -1), out = Vector3.xAxis },
		{ from = corner(1, -1), to = corner(-1, -1), out = -Vector3.zAxis },
		{ from = corner(-1, -1), to = corner(-1, 1), out = -Vector3.xAxis },
	}
end

-- The rocks all around the island. Returns where they stand in the water, for the foam.
function Island.rocks(parent: Instance, settings: Config.LobbySettings): { Foot }
	-- (Always the same rocks: they are drawn from a fixed number.)
	local random = Random.new(27)
	local feet: { Foot } = {}
	local start = CORNER_WIDTH / 2 - CORNER_IN
	for _, side in sidesOf(settings) do
		local along = (side.to - side.from).Unit
		local length = (side.to - side.from).Magnitude
		-- The rock that cuts the corner this side starts at.
		local before = side.out:Cross(UP)
		if before:Dot(along) > 0 then
			before = -before
		end
		local cornerOut = (side.out + before).Unit
		local cornerAt = side.from - cornerOut * CORNER_IN
		table.insert(feet, rock(parent, CFrame.lookAt(cornerAt, cornerAt + cornerOut), CORNER_WIDTH, random))

		local at = start
		while at < length - start do
			local left = length - start - at
			local width = math.min(between(random, ROCK_WIDTH), left)
			if left - width < ROCK_WIDTH.Min then
				width = if left > ROCK_WIDTH.Max then left / 2 else left
			end
			local spot = side.from + along * (at + width / 2)
			local turn = CFrame.Angles(0, math.rad(between(random, ROCK_TURN)), 0)
			table.insert(feet, rock(parent, CFrame.lookAt(spot, spot + side.out) * turn, width + 0.35, random))
			at += width
		end
	end
	for index, side in sidesOf(settings) do
		-- (Every one has its own stretch of the side, so they never run through each other.)
		local stretch = (side.to - side.from).Magnitude / LEDGES[index]
		for place = 1, LEDGES[index] do
			local width, down, out =
				between(random, LEDGE_WIDTH), between(random, LEDGE_DOWN), between(random, LEDGE_OUT)
			local room = (stretch - width) / 2 - 0.5
			local at = (place - 0.5) * stretch + random:NextNumber(-room, room)
			local spot = side.from + (side.to - side.from).Unit * at
			local frame = CFrame.lookAt(spot, spot + side.out)
				* CFrame.Angles(0, math.rad(between(random, LEDGE_TURN)), 0)
			table.insert(feet, ledge(parent, frame, width, down, out, random))
			if random:NextNumber() < LEAN_SHARE then
				local small = between(random, LEAN_WIDTH)
				local aside = (width + small) / 2 - 0.3
				table.insert(
					feet,
					ledge(
						parent,
						frame * CFrame.new(if random:NextNumber() < 0.5 then aside else -aside, 0, 0),
						small,
						math.min(down + between(random, LEAN_DOWN), LEDGE_DOWN.Max + 0.6),
						out - LEAN_IN,
						random
					)
				)
			end
		end
	end
	return feet
end

-- The sand on top, in four slabs around the field.
function Island.sand(parent: Instance, settings: Config.LobbySettings)
	local edge = settings.size / 2 - Vector2.one * SAND_INSET
	local function slab(min: Vector2, max: Vector2)
		local size, middle = max - min, (min + max) / 2
		Shapes.place(
			parent,
			"Sand",
			Shapes.block(
				Vector3.new(size.X, SAND_THICKNESS, size.Y),
				CFrame.new(settings.center + Vector3.new(middle.X, -SAND_THICKNESS / 2, middle.Y)),
				Shapes.SAND,
				GRAIN
			)
		)
	end
	slab(-edge, Vector2.new(FIELD_MIN.X, edge.Y))
	slab(Vector2.new(FIELD_MAX.X, -edge.Y), edge)
	slab(Vector2.new(FIELD_MIN.X, -edge.Y), Vector2.new(FIELD_MAX.X, FIELD_MIN.Y))
	slab(Vector2.new(FIELD_MIN.X, FIELD_MAX.Y), Vector2.new(FIELD_MAX.X, edge.Y))
end

-- The wooden rim of a hole and the wall inside it, around the middle of the world. Waits.
local function rim(): PartOperation
	local pieces: { BasePart } = {}
	local turn = math.pi * 2 / RIM_PLANKS
	local function ringOf(
		inner: number,
		outer: number,
		bottom: number,
		top: number,
		gap: number,
		paint: (n: number) -> Color3
	)
		local wide = 2 * outer * math.tan(turn / 2) - gap
		for index = 1, RIM_PLANKS do
			table.insert(
				pieces,
				Shapes.block(
					Vector3.new(wide, top - bottom, outer - inner),
					CFrame.Angles(0, index * turn, 0) * CFrame.new(0, (top + bottom) / 2, -(inner + outer) / 2),
					paint(index)
				)
			)
		end
	end
	local inner, outer = HOLE / 2, RIM / 2
	-- The planks on top, with thin dark gaps between them, on a darker ring that is a little wider.
	ringOf(inner, outer - 0.08, 0, RIM_HEIGHT, 0.05, function(index: number): Color3
		return Shapes.WOOD:Lerp(Shapes.WOOD_LIGHT, 0.35 + (index * 5 % 7) / 14)
	end)
	ringOf(inner + 0.05, outer, -0.2, RIM_HEIGHT - 0.12, 0, function(): Color3
		return Shapes.WOOD:Lerp(Shapes.WOOD_DARK, 0.35)
	end)
	-- The wall of the hole.
	ringOf(inner + 0.03, inner + 0.3, -HOLE_DEPTH, 0.1, 0, function(): Color3
		return Shapes.WOOD_DARK
	end)
	return Shapes.join("HoleRim", pieces)
end

-- The field of Punch-a-Pop, with its line and holes. Waits.
function Island.field(parent: Instance, settings: Config.LobbySettings)
	local size, middle = FIELD_MAX - FIELD_MIN, (FIELD_MIN + FIELD_MAX) / 2
	local center = settings.center + Vector3.new(middle.X, 0, middle.Y)
	local slab = Shapes.block(
		Vector3.new(size.X, FIELD_THICKNESS, size.Y),
		CFrame.new(center + UP * (PAINT - FIELD_THICKNESS / 2)),
		Shapes.FIELD
	)
	local holes: { BasePart } = {}
	for _, hole in ParkRules.holes(Config.park) do
		local floor = ParkRules.spot(settings, hole)
		table.insert(holes, Shapes.disc((HOLE + RIM) / 2, 4, floor, Shapes.FIELD))
	end
	local field = Shapes.cut("PopField", slab, holes)
	local rimShape = rim()
	field.Parent = parent

	for _, hole in ParkRules.holes(Config.park) do
		local floor = ParkRules.spot(settings, hole)
		Shapes.place(parent, "HoleRim", Shapes.stamp(rimShape, CFrame.new(floor)))
		local dark = Shapes.disc(HOLE + 0.3, 0.1, floor - UP * HOLE_DEPTH, Shapes.INK)
		dark.CastShadow = false
		Shapes.place(parent, "HoleDark", dark)
	end

	local half = size / 2 - Vector2.one * (LINE_INSET + LINE_WIDTH / 2)
	local paint = center + UP * (PAINT + 0.01)
	for _, side in { -1, 1 } do
		local across = Shapes.block(
			Vector3.new(half.X * 2 + LINE_WIDTH, 0.04, LINE_WIDTH),
			CFrame.new(paint + Vector3.new(0, 0, side * half.Y)),
			Shapes.WHITE
		)
		local along = Shapes.block(
			Vector3.new(LINE_WIDTH, 0.04, half.Y * 2 - LINE_WIDTH),
			CFrame.new(paint + Vector3.new(side * half.X, 0, 0)),
			Shapes.WHITE
		)
		across.CastShadow = false
		along.CastShadow = false
		Shapes.place(parent, "FieldLine", across, along)
	end
end

-- The white ring on the sand where players appear, with the glove in the middle. Waits.
function Island.spawnRing(parent: Instance, settings: Config.LobbySettings, glove: PartOperation)
	local paint = CFrame.new(settings.center + settings.spawnOffset + UP * PAINT)
	local gaps: { BasePart } = { Shapes.disc(RING - RING_BAND * 2, 1, Vector3.zero, Shapes.WHITE) }
	for index = 1, RING_ARCS do
		table.insert(
			gaps,
			Shapes.block(
				Vector3.new(RING_GAP, 1, RING),
				CFrame.Angles(0, index * math.pi * 2 / RING_ARCS, 0) * CFrame.new(0, 0, -RING / 2),
				Shapes.WHITE
			)
		)
	end
	local ring = Shapes.cut("SpawnRing", Shapes.disc(RING, 0.06, Vector3.zero, Shapes.WHITE), gaps)
	local mark = Shapes.stamp(ring, paint)
	local middle = Shapes.stamp(glove, paint * CFrame.new(0, -0.05, 0), RING_GLOVE)
	mark.CastShadow = false
	middle.CastShadow = false
	Shapes.place(parent, "SpawnRing", mark)
	Shapes.place(parent, "SpawnGlove", middle)
end

-- Foam on the water, along the feet of the rocks. Waits.
function Island.foam(parent: Instance, feet: { Foot }, waterTop: number)
	local random = Random.new(9)
	-- Whether a spot is under one of the lower rocks that stick out.
	local function isCovered(spot: Vector3, by: Foot): boolean
		for _, foot in feet do
			local inside = foot.frame:PointToObjectSpace(spot)
			local out = -inside.Z
			if
				foot.ledge
				and foot ~= by
				and math.abs(inside.X) < foot.width / 2
				and out > -LEDGE_INWARD
				and out < foot.out
			then
				return true
			end
		end
		return false
	end
	for _, layer in FOAM do
		local discs: { BasePart } = {}
		-- Discs along a line at the foot of a rock (both ends as seen from its frame), moved out of it the way `out` points.
		local function along(foot: Foot, from: Vector3, to: Vector3, out: Vector3)
			local length = (to - from).Magnitude
			local at = layer.step * random:NextNumber(0, 0.5)
			while at <= length do
				local spot = foot.frame * (from + (to - from).Unit * at + out * between(random, layer.out))
				local width = between(random, layer.width)
				if not isCovered(spot, foot) then
					local middle = Vector3.new(spot.X, waterTop + layer.height, spot.Z)
					table.insert(discs, Shapes.disc(width, FOAM_THICKNESS, middle, Shapes.WHITE))
				end
				at += layer.step * random:NextNumber(0.7, 1.3)
			end
		end
		for _, foot in feet do
			local half = foot.width / 2
			along(foot, Vector3.new(-half, 0, -foot.out), Vector3.new(half, 0, -foot.out), -Vector3.zAxis)
			if foot.ledge then
				along(foot, Vector3.new(-half, 0, -0.8), Vector3.new(-half, 0, -foot.out), -Vector3.xAxis)
				along(foot, Vector3.new(half, 0, -0.8), Vector3.new(half, 0, -foot.out), Vector3.xAxis)
			end
		end
		local foam = Shapes.join(layer.name, discs)
		foam.Transparency = layer.transparency
		foam.CastShadow = false
		foam.Parent = parent
	end
end

return Island
