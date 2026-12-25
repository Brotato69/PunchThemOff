--!strict

-- The look of one glove: a boxing glove with a cuff on a spring, held in front of the chest, in the glove skin and
-- spring style its owner wears (see Catalogue). Built from plain parts on each screen (nothing is sent over the
-- network) and posed every frame by GloveView. The glove and the spring can also be built apart, for the pictures in the
-- shop, so what a player sees there is what they get. Its shape is only a look: the server decides every hit with its
-- own sizes (Config.glove).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

-- The glove, in studs from its middle; the punch goes along -Z, and the thumb is on the right (+X), a little up. The
-- fist is a ball; behind it the palm narrows to the cuff, with a thicker rim at the wrist.
local FIST = 2
local PALM_SIZE, PALM_AT = Vector3.new(1.66, 1.66, 1.7), CFrame.new(0, -0.05, 0.6)
local THUMB_SIZE = Vector3.new(0.78, 0.8, 1.5)
local THUMB_AT = CFrame.new(0.78, 0.42, 0.12) * CFrame.Angles(math.rad(8), math.rad(14), 0)
-- (A cylinder's length runs along its X axis: this turns it to run along the punch.)
local ALONG = CFrame.Angles(0, math.rad(90), 0)
local CUFF_SIZE, CUFF_AT = Vector3.new(0.6, 1.5, 1.5), CFrame.new(0, 0, 1.12) * ALONG
local RIM_SIZE, RIM_AT = Vector3.new(0.2, 1.68, 1.68), CFrame.new(0, 0, 1.36) * ALONG
-- A zigzag spring: how many straight pieces it is made of, and how far it zigzags to each side, in studs.
local ZIGZAG_PIECES = 10
local ZIGZAG = 0.6
-- A coil spring: how many straight pieces it is made of, how many of them make one turn, and how wide the turns are.
local COIL_PIECES = 24
local COIL_PIECES_PER_TURN = 8
local COIL_RADIUS = 0.5
-- How many times as many pieces a fine coil has.
local FINE = 3
-- How far in front of the body's middle the spring starts, in studs.
local SPRING_START = 0.3
-- The sparkles around the flashier gloves: how many a second, how long each lasts, and how big they start.
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SPARKLE_RATE = 10
local SPARKLE_SECONDS = NumberRange.new(0.35, 0.7)
local SPARKLE_STUDS = 0.7
-- A rainbow glove runs through every colour in this many seconds.
local RAINBOW_SECONDS = 4

local GloveRig = {
	-- How far behind the glove's middle the spring ends (inside the cuff), in studs.
	SPRING_END = 1,
}

-- A glove without its spring.
export type Glove = {
	-- Puts its middle at `facing`, punching the way that looks.
	place: (facing: CFrame) -> (),
	setVisible: (visible: boolean) -> (),
}

-- A spring without its glove.
export type Spring = {
	-- Lets it run `length` studs from `from`, the way that looks.
	place: (from: CFrame, length: number) -> (),
	setVisible: (visible: boolean) -> (),
}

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

-- An egg shape as long, wide and high as `size` (a ball part can only be round).
local function makeOval(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = makePart(name, Enum.PartType.Block, size, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- A function that shows or hides these parts, and does nothing when they already are.
local function visibility(parts: { BasePart }): (visible: boolean) -> ()
	local shown = true
	return function(visible: boolean)
		if visible == shown then
			return
		end
		shown = visible
		for _, part in parts do
			part.Transparency = if visible then 0 else 1
		end
	end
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

-- Builds a glove in this skin into `parent`. (The cuff is plain cloth, whatever the glove is made of.)
function GloveRig.glove(parent: Instance, look: Catalogue.GloveLook): Glove
	local material = look.material
	local fist = makePart("Fist", Enum.PartType.Ball, Vector3.one * FIST, look.glove, material)
	local palm = makeOval("Palm", PALM_SIZE, look.glove, material)
	local thumb = makeOval("Thumb", THUMB_SIZE, look.thumb or look.glove, material)
	local cuff = makePart("Cuff", Enum.PartType.Cylinder, CUFF_SIZE, look.cuff, Enum.Material.SmoothPlastic)
	local rim = makePart("Rim", Enum.PartType.Cylinder, RIM_SIZE, look.cuff, Enum.Material.SmoothPlastic)
	local parts: { BasePart } = { fist, palm, thumb, cuff, rim }
	for _, part in parts do
		part.Parent = parent
	end
	local sparkles = if look.sparkles ~= nil then addSparkles(fist, look.sparkles) else nil
	local setVisible = visibility(parts)

	return {
		place = function(facing: CFrame)
			fist.CFrame = facing
			palm.CFrame = facing * PALM_AT
			thumb.CFrame = facing * THUMB_AT
			cuff.CFrame = facing * CUFF_AT
			rim.CFrame = facing * RIM_AT
			if look.rainbow then
				local color = Color3.fromHSV((os.clock() / RAINBOW_SECONDS) % 1, 0.7, 1)
				fist.Color = color
				palm.Color = color
				thumb.Color = look.thumb or color
			end
		end,
		setVisible = function(visible: boolean)
			setVisible(visible)
			if sparkles ~= nil then
				sparkles.Enabled = visible
			end
		end,
	}
end

-- Builds a spring in this style into `parent`: straight pieces of round wire from bend to bend. They take its colours in
-- turn, so two colours make stripes. A `fine` one (for a big picture) has its coils made of more pieces, so they are
-- rounder.
function GloveRig.spring(parent: Instance, look: Catalogue.SpringLook, fine: boolean?): Spring
	local coil = look.shape == "Coil"
	local detail = if coil and fine then FINE else 1
	local count = (if coil then COIL_PIECES else ZIGZAG_PIECES) * detail
	local thickness = look.thickness
	local pieces: { BasePart } = {}
	for index = 1, count do
		local color = look.colors[(index - 1) // detail % #look.colors + 1]
		local piece = makePart(`Coil{index}`, Enum.PartType.Cylinder, Vector3.one * thickness, color, look.material)
		piece.CastShadow = false
		piece.Parent = parent
		table.insert(pieces, piece)
	end

	-- How far to the right of the spring's middle line, and above it, each of its bends lies. The last one is its end.
	local bends: { Vector2 } = {}
	for index = 1, count - 1 do
		if coil then
			local angle = index * 2 * math.pi / (COIL_PIECES_PER_TURN * detail)
			bends[index] = Vector2.new(math.cos(angle), math.sin(angle)) * COIL_RADIUS
		else
			bends[index] = Vector2.new(if index % 2 == 0 then -ZIGZAG else ZIGZAG, 0)
		end
	end
	bends[count] = Vector2.zero

	local places: { CFrame } = table.create(count)
	local placed = -1
	return {
		place = function(from: CFrame, length: number)
			-- (The pieces are only made longer or shorter when the spring is: a held glove just moves along with its body.)
			local resize = length ~= placed
			placed = length
			local start, right, up = from.Position, from.RightVector, from.UpVector
			local step = from.LookVector * (length / count)
			local previous = start
			for index, piece in pieces do
				local bend = bends[index]
				local at = start + step * index + right * bend.X + up * bend.Y
				if resize then
					piece.Size = Vector3.new((at - previous).Magnitude + thickness / 2, thickness, thickness)
				end
				places[index] = CFrame.lookAt((previous + at) / 2, at) * ALONG
				previous = at
			end
			-- (All in one go, which costs less than one by one: with eight players there are some two hundred pieces.)
			Workspace:BulkMoveTo(pieces, places, Enum.BulkMoveMode.FireCFrameChanged)
		end,
		setVisible = visibility(pieces),
	}
end

-- Builds a glove on its spring into `parent`, in this glove skin and spring style.
function GloveRig.new(parent: Instance, look: Catalogue.GloveLook, springLook: Catalogue.SpringLook): GloveRig
	local settings = Config.glove
	local model = Instance.new("Model")
	model.Name = "Glove"
	local glove = GloveRig.glove(model, look)
	local spring = GloveRig.spring(model, springLook)
	model.Parent = parent

	return {
		pose = function(root: CFrame, extension: number)
			local direction = PunchRules.flatDirection(root.LookVector)
			local center = PunchRules.heldPosition(root.Position, direction, settings) + direction * extension
			local facing = CFrame.lookAt(center, center + direction)
			glove.place(facing)
			-- The spring runs from just in front of the body into the cuff.
			local toStart = settings.heldDistance + extension - SPRING_START
			spring.place(facing * CFrame.new(0, 0, toStart), math.max(toStart - GloveRig.SPRING_END, 0.1))
		end,
		setVisible = function(visible: boolean)
			glove.setVisible(visible)
			spring.setVisible(visible)
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return GloveRig
