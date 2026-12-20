--!strict

-- The look of one glove: a boxing glove with a cuff on a spring, held in front of the chest, in the glove skin and
-- spring style its owner wears (see Catalogue). Built from plain parts on each screen (nothing is sent over the
-- network) and posed every frame by GloveView.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

local GloveRig = {}

-- A zigzag spring: how many straight pieces it is made of, and how far it zigzags to each side, in studs.
local ZIGZAG_PIECES = 10
local ZIGZAG = 0.6
-- A coil spring: how many straight pieces it is made of, how many of them make one turn, and how wide the turns are.
local COIL_PIECES = 18
local COIL_PIECES_PER_TURN = 6
local COIL_RADIUS = 0.5
-- How far in front of the body's middle the spring starts, and how far behind the glove's middle it ends, in studs.
local SPRING_START = 0.3
local SPRING_END = 1
-- The sparkles around the flashier gloves: how many a second, how long each lasts, and how big they start.
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SPARKLE_RATE = 10
local SPARKLE_SECONDS = NumberRange.new(0.35, 0.7)
local SPARKLE_STUDS = 0.7
-- A rainbow glove runs through every colour in this many seconds.
local RAINBOW_SECONDS = 4

export type GloveRig = {
	-- Puts the glove `extension` studs out (0: held) for a body whose middle is at `root`.
	pose: (root: CFrame, extension: number) -> (),
	setVisible: (visible: boolean) -> (),
	destroy: () -> (),
}

local function makePart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- Sparkles coming off the surface of the glove, left behind as it moves.
local function addSparkles(fist: BasePart, color: Color3): ParticleEmitter
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Texture = SPARKLE_TEXTURE
	sparkles.Color = ColorSequence.new(color)
	sparkles.LightEmission = 1
	sparkles.LightInfluence = 0
	sparkles.Rate = SPARKLE_RATE
	sparkles.Lifetime = SPARKLE_SECONDS
	sparkles.Speed = NumberRange.new(0.5, 1.5)
	sparkles.Shape = Enum.ParticleEmitterShape.Sphere
	sparkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparkles.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	sparkles.RotSpeed = NumberRange.new(-90, 90)
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, SPARKLE_STUDS),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Parent = fist
	return sparkles
end

-- Builds a glove into `parent`, in this glove skin and spring style.
function GloveRig.new(parent: Instance, look: Catalogue.GloveLook, spring: Catalogue.SpringLook): GloveRig
	local glove = Config.glove
	local model = Instance.new("Model")
	model.Name = "Glove"

	local thumbColor = look.thumb or look.glove
	local fist = makePart("Fist", Enum.PartType.Ball, Vector3.new(2, 2, 2), look.glove, look.material)
	local thumb = makePart("Thumb", Enum.PartType.Ball, Vector3.one * 0.9, thumbColor, look.material)
	local cuff = makePart("Cuff", Enum.PartType.Cylinder, Vector3.new(0.6, 1.5, 1.5), look.cuff, look.material)
	fist.Parent = model
	thumb.Parent = model
	cuff.Parent = model
	local sparkles = if look.sparkles ~= nil then addSparkles(fist, look.sparkles) else nil

	-- The spring's pieces take its colours in turn, so two colours make stripes.
	local coil = spring.shape == "Coil"
	local count = if coil then COIL_PIECES else ZIGZAG_PIECES
	local pieces: { Part } = {}
	for index = 1, count do
		local color = spring.colors[(index - 1) % #spring.colors + 1]
		local size = Vector3.new(spring.thickness, spring.thickness, 1)
		local piece = makePart(`Coil{index}`, Enum.PartType.Block, size, color, spring.material)
		piece.CastShadow = false
		piece.Parent = model
		table.insert(pieces, piece)
	end
	local parts: { BasePart } = { fist, thumb, cuff }
	for _, piece in pieces do
		table.insert(parts, piece)
	end
	model.Parent = parent

	-- Where the spring bends for the `index`-th time, on its way from `start` to its end `length` studs along
	-- `direction`.
	local function bendAt(index: number, start: Vector3, direction: Vector3, side: Vector3, length: number): Vector3
		local along = start + direction * (length * index / count)
		if coil then
			local angle = index * 2 * math.pi / COIL_PIECES_PER_TURN
			return along + (side * math.cos(angle) + Vector3.yAxis * math.sin(angle)) * COIL_RADIUS
		end
		return along + side * (ZIGZAG * (if index % 2 == 0 then -1 else 1))
	end

	return {
		pose = function(root: CFrame, extension: number)
			local direction = PunchRules.flatDirection(root.LookVector)
			local side = direction:Cross(Vector3.yAxis)
			local center = PunchRules.heldPosition(root.Position, direction, glove) + direction * extension
			local facing = CFrame.lookAt(center, center + direction)
			fist.CFrame = facing
			thumb.CFrame = facing * CFrame.new(0.55, 0.5, 0.15)
			-- A cylinder's length runs along its X axis; turn it to point along the punch.
			cuff.CFrame = facing * CFrame.new(0, 0, 1.05) * CFrame.Angles(0, math.rad(90), 0)
			if look.rainbow then
				local color = Color3.fromHSV((os.clock() / RAINBOW_SECONDS) % 1, 0.7, 1)
				fist.Color = color
				thumb.Color = look.thumb or color
			end

			local start = root.Position + Vector3.new(0, glove.heldHeight, 0) + direction * SPRING_START
			local finish = center - direction * SPRING_END
			local length = math.max((finish - start):Dot(direction), 0.1)
			local previous = start
			for index, piece in pieces do
				local nextPoint = if index == count then finish else bendAt(index, start, direction, side, length)
				local middle = (previous + nextPoint) / 2
				piece.Size = Vector3.new(spring.thickness, spring.thickness, (nextPoint - previous).Magnitude)
				piece.CFrame = CFrame.lookAt(middle, nextPoint)
				previous = nextPoint
			end
		end,
		setVisible = function(visible: boolean)
			for _, part in parts do
				part.Transparency = if visible then 0 else 1
			end
			if sparkles ~= nil then
				sparkles.Enabled = visible
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return GloveRig
