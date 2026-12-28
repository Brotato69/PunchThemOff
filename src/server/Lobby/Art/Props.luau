--!strict

-- The wooden things around the lobby: flags with the game's glove, strings of little coloured flags, the boxing gloves on
-- the Punch-a-Pop sign, and the small sign next to a training dummy that counts the punches.
local Shapes = require(script.Parent.Shapes)

local Props = {}

local UP = Vector3.yAxis
local WOOD = Enum.Material.Wood

-- A flag: how high its pole is and how far it leans, and how long and high its cloth is, in studs.
local POLE_HEIGHT = 10.4
local POLE_LEAN = 0.7
local POLE_WIDTH = 0.42
local CLOTH = Vector2.new(4.2, 2.9)
-- The cloth hangs in this many strips, which wave this far to either side.
local CLOTH_STRIPS = 8
local CLOTH_WAVE = 0.13
local CLOTH_THICKNESS = 0.1
-- How much bigger than itself the glove on it is, and how far it is turned (degrees).
local CLOTH_GLOVE = 1.02
local CLOTH_GLOVE_TURN = -38

-- The little flags on a string: how wide and long they are, and their colours in turn.
local PENNANT = Vector2.new(0.86, 1.05)
local PENNANT_COLORS = { Shapes.GOLD, Shapes.TEAL, Shapes.ORANGE, Shapes.GOLD, Shapes.RED }
local CORD = 0.08

-- The sign that counts the punches: how wide and high its board is, how high it hangs, and how wide its posts are.
local COUNTER = Vector2.new(4.5, 2.5)
local COUNTER_BOTTOM = 2.3
local COUNTER_POST = 0.42
local COUNTER_PIXELS = 60
local COUNTER_COLOR = Color3.fromRGB(255, 232, 198)

export type CounterSign = {
	model: Model,
	-- Shows how many of the punches are in.
	show: (hits: number) -> (),
}

-- A flag on a pole at `foot`. Its cloth blows to the side of `out` (1: right, -1: left). Waits.
function Props.flag(parent: Instance, foot: Vector3, out: number, glove: PartOperation)
	local side = Vector3.xAxis * out
	local top = foot + UP * POLE_HEIGHT + side * POLE_LEAN
	local pole = (top - foot).Unit
	local flag = Instance.new("Model")
	flag.Name = "Flag"
	Shapes.place(
		flag,
		"Pole",
		Shapes.beam(foot - UP * 0.2, top, POLE_WIDTH, Shapes.WOOD, WOOD),
		Shapes.disc(0.95, 0.6, top + UP * 0.1, Shapes.WOOD_LIGHT, WOOD),
		Shapes.disc(0.66, 0.34, top - pole * 0.5, Shapes.ROPE)
	)

	-- The cloth, from the pole outward: it dips a little to its end, and waves.
	local start = top - pole * 0.62 + side * (POLE_WIDTH / 2)
	local function at(share: number, down: number): Vector3
		local wave = CLOTH_WAVE * math.sin((share - 0.25) * math.pi * 2)
		local dip = 0.3 * share + 0.16 * math.sin(share * math.pi * 2)
		return start + side * (CLOTH.X * share) - UP * (dip + CLOTH.Y * down) + Vector3.zAxis * wave
	end
	local strips: { BasePart } = {}
	for index = 1, CLOTH_STRIPS do
		local from, to = (index - 1) / CLOTH_STRIPS, index / CLOTH_STRIPS
		Shapes.quad(strips, at(from, 0), at(to, 0), at(to, 1), at(from, 1), CLOTH_THICKNESS, Shapes.RED)
	end
	Shapes.place(flag, "Cloth", Shapes.join("Cloth", strips))
	local middle = at(0.52, 0.5)
	for _, front in { 1, -1 } do
		-- (The glove lies flat, its front up: here it stands, looking to the front or the back.)
		local frame = CFrame.lookAt(middle, middle - Vector3.zAxis * front)
			* CFrame.new(0, 0, 0.12)
			* CFrame.Angles(0, 0, math.rad(CLOTH_GLOVE_TURN))
			* CFrame.Angles(math.rad(90), 0, 0)
		Shapes.place(flag, "Glove", Shapes.stamp(glove, frame, CLOTH_GLOVE))
	end
	Shapes.fadesInTheWay(flag)
	flag.Parent = parent
end

-- A short post that a string of little flags hangs from.
function Props.stake(parent: Instance, foot: Vector3, top: Vector3)
	Shapes.place(
		parent,
		"Stake",
		Shapes.beam(foot - UP * 0.2, top + UP * 0.25, 0.3, Shapes.WOOD, WOOD),
		Shapes.disc(0.46, 0.2, top, Shapes.ROPE)
	)
end

-- A string of `count` little flags from one point to another, hanging down `sag` studs in the middle. Waits.
function Props.bunting(parent: Instance, from: Vector3, to: Vector3, sag: number, count: number)
	local function at(share: number): Vector3
		return from:Lerp(to, share) - UP * (sag * 4 * share * (1 - share))
	end
	local pieces: { BasePart } = {}
	local steps = count * 2 + 2
	for index = 1, steps do
		table.insert(pieces, Shapes.rod(at((index - 1) / steps), at(index / steps), CORD, Shapes.ROPE))
	end
	for index = 1, count do
		local middle = (index * 2) / steps
		local along = (at(middle + 0.02) - at(middle - 0.02)).Unit * (PENNANT.X / 2)
		local spot = at(middle)
		Shapes.triangle(
			pieces,
			spot - along,
			spot + along,
			spot - UP * PENNANT.Y,
			0.07,
			PENNANT_COLORS[(index - 1) % #PENNANT_COLORS + 1]
		)
	end
	Shapes.place(parent, "Bunting", Shapes.join("Bunting", pieces))
end

-- A red boxing glove, about `size` studs high, looking the way `frame` looks. `side` (1 or -1) is where its thumb is.
function Props.boxingGlove(parent: Instance, frame: CFrame, size: number, side: number)
	local shine = Enum.Material.SmoothPlastic
	local deep = Shapes.RED:Lerp(Shapes.INK, 0.22)
	Shapes.place(
		parent,
		"BoxingGlove",
		Shapes.oval(Vector3.new(1, 0.86, 0.74) * size, frame * CFrame.new(0, 0.12 * size, 0), Shapes.RED, shine),
		Shapes.oval(
			Vector3.new(0.42, 0.56, 0.5) * size,
			frame * CFrame.new(side * 0.36 * size, -0.1 * size, -0.2 * size) * CFrame.Angles(0, 0, side * math.rad(-32)),
			Shapes.RED,
			shine
		),
		Shapes.oval(Vector3.new(0.66, 0.4, 0.62) * size, frame * CFrame.new(0, -0.36 * size, 0), deep, shine)
	)
end

-- The sign that counts a player's punches on their training dummy, out of `total`. `frame` is on the floor, looking the
-- way the sign looks.
function Props.counterSign(frame: CFrame, total: number): CounterSign
	local model = Instance.new("Model")
	model.Name = "HitCounter"
	local middle = COUNTER_BOTTOM + COUNTER.Y / 2
	for _, side in { -1, 1 } do
		local x = side * (COUNTER.X / 2 - 0.55)
		Shapes.place(
			model,
			"Post",
			Shapes.block(
				Vector3.new(COUNTER_POST, middle, COUNTER_POST),
				frame * CFrame.new(x, middle / 2, 0.24),
				Shapes.WOOD_DARK,
				WOOD
			)
		)
		-- Three planks on either side of the board, each a little out of line.
		for plank = 1, 3 do
			Shapes.place(
				model,
				"Plank",
				Shapes.block(
					Vector3.new(0.62, COUNTER.Y / 3 - 0.03, 0.34),
					frame
						* CFrame.new(
							side * (COUNTER.X / 2 - 0.24 + (plank % 2) * 0.06),
							COUNTER_BOTTOM + (plank - 0.5) * COUNTER.Y / 3,
							0
						),
					Shapes.WOOD:Lerp(Shapes.WOOD_LIGHT, 0.25 + (plank % 2) * 0.3),
					WOOD
				)
			)
		end
	end
	Shapes.place(
		model,
		"Frame",
		Shapes.block(
			Vector3.new(COUNTER.X + 0.1, 0.36, 0.5),
			frame * CFrame.new(0, COUNTER_BOTTOM + COUNTER.Y - 0.02, 0),
			Shapes.WOOD_LIGHT,
			WOOD
		),
		Shapes.block(
			Vector3.new(COUNTER.X, 0.3, 0.44),
			frame * CFrame.new(0, COUNTER_BOTTOM + 0.05, 0),
			Shapes.WOOD:Lerp(Shapes.WOOD_LIGHT, 0.4),
			WOOD
		)
	)
	local board = Shapes.block(
		Vector3.new(COUNTER.X - 0.86, COUNTER.Y - 0.36, 0.24),
		frame * CFrame.new(0, middle, -0.06),
		COUNTER_COLOR
	)
	board.Name = "Board"
	board.Parent = model
	model.PrimaryPart = board

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Count"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = COUNTER_PIXELS
	gui.LightInfluence = 0.3
	local text = Instance.new("TextLabel")
	text.Name = "Hits"
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.35)
	text.Size = UDim2.fromScale(0.9, 0.5)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	text.TextColor3 = Shapes.INK
	text.Parent = gui
	local dots: { Frame } = {}
	for index = 1, total do
		local dot = Instance.new("Frame")
		dot.Name = `Hit{index}`
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5 + (index - (total + 1) / 2) * 0.24, 0.77)
		dot.Size = UDim2.fromScale(0.3, 0.3)
		dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
		dot.BorderSizePixel = 0
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = dot
		dot.Parent = gui
		dots[index] = dot
	end
	gui.Parent = board

	local function show(hits: number)
		text.Text = `{hits} / {total} HITS`
		for index, dot in dots do
			dot.BackgroundColor3 = if index <= hits then Shapes.RED else Shapes.STONE_GRAY
		end
	end
	show(0)
	Shapes.fadesInTheWay(model)
	return { model = model, show = show }
end

return Props
