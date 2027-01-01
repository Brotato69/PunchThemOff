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

-- The dorsal padding faces +Y, the palm faces -Y and the punch travels along -Z.
-- Keep the nose one stud ahead of the rig origin, even as the padding tapers into the wrist.
local BACK_SIZE = Vector3.new(1.94, 1.675, 2.14)
local BACK = CFrame.new(0, 0.118, 0.025) * CFrame.Angles(math.rad(6), 0, 0)
local ALONG = CFrame.Angles(0, math.rad(90), 0)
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
	place: (facing: CFrame, scale: number?) -> (),
	setVisible: (visible: boolean) -> (),
}

-- A spring without its glove.
export type Spring = {
	-- Lets it run `length` studs from `from`, the way that looks.
	place: (from: CFrame, length: number, scale: number?) -> (),
	setVisible: (visible: boolean) -> (),
}

export type GloveRig = {
	-- Puts the glove `extension` studs out (0: held) for a body whose middle is at `root`.
	pose: (root: CFrame, extension: number, firstPerson: Camera?) -> (),
	-- Puts its middle at `facing`, on a spring that is this far out, whichever way that looks (for the knockout replay,
	-- where it stays on a body that tumbles).
	place: (facing: CFrame, extension: number) -> (),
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

local function scaled(offset: CFrame, factor: number): CFrame
	if factor == 1 then
		return offset
	end
	return offset.Rotation + offset.Position * factor
end

-- The same panels are used for gameplay and the shop. Only the outer shell takes the skin's finish.
function GloveRig.glove(parent: Instance, look: Catalogue.GloveLook): Glove
	local material = look.material
	local v, cf, rotate = Vector3.new, CFrame.new, CFrame.Angles
	local ink = Color3.fromRGB(20, 23, 37)
	local white = Color3.fromRGB(250, 248, 241)
	local lining = look.glove:Lerp(ink, 0.48)
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local function attach(part: Part, at: CFrame): Part
		table.insert(offsets, at)
		table.insert(parts, part)
		return part
	end
	local function pad(name: string, at: CFrame, size: Vector3, color: Color3, finish: Enum.Material?): Part
		return attach(makeOval(name, size, color, finish or material), at)
	end
	local function band(name: string, z: number, width: number, diameter: number, color: Color3)
		attach(
			makePart(name, Enum.PartType.Cylinder, v(width, diameter, diameter), color, Enum.Material.SmoothPlastic),
			cf(0, 0, z) * ALONG
		)
	end
	local function patch(name: string, at: CFrame, size: Vector3, color: Color3)
		attach(makePart(name, Enum.PartType.Block, size, color, Enum.Material.SmoothPlastic), at)
	end

	local fist = pad("Fist", BACK, BACK_SIZE, look.glove)
	local fingers = pad("FingerRoll", cf(-0.04, -0.352, -0.29), v(1.68, 1.11, 1.16), look.glove)
	local palm = pad("Palm", cf(-0.04, -0.1, 0.43), v(1.51, 1.22, 1.35), look.glove)
	-- A recessed grip under the curled fingers, with the thumb sewn to its outer edge.
	pad("Grip", cf(-0.09, -0.58, 0.08), v(1.36, 0.455, 0.47), lining, Enum.Material.SmoothPlastic)
	pad("PalmPanel", cf(-0.055, -0.56, 0.456), v(1.18, 0.46, 0.8), look.cuff, Enum.Material.SmoothPlastic)
	local thumbAt = cf(0.78, -0.37, 0.19) * rotate(math.rad(-22), math.rad(-17), 0)
	pad("ThumbSeam", thumbAt * cf(-0.09, 0.077, 0), v(0.65, 0.73, 1.37), lining, Enum.Material.SmoothPlastic)
	local thumb = pad("Thumb", thumbAt, v(0.72, 0.78, 1.49), look.thumb or look.glove)
	for i = -1, 1 do
		pad(
			"Vent",
			cf(-0.12 + 0.155 * i, -0.779 + 0.01 * i * i, 0.4),
			v(0.071, 0.044, 0.071),
			ink,
			Enum.Material.SmoothPlastic
		)
	end

	-- Bound wrist wrap with an inset opening for the spring.
	band("Cuff", 1.14, 0.68, 1.48, look.cuff)
	band("Binding", 0.815, 0.085, 1.54, ink)
	band("Rim", 1.455, 0.095, 1.54, ink)
	band("Lining", 1.508, 0.022, 1.35, lining)
	band("Opening", 1.52, 0.018, 1.13, ink)
	patch("Strap", cf(0, 0.691, 1.135), v(0.758, 0.156, 0.452), look.cuff)
	patch("Label", cf(0, 0.77, 1.135), v(0.656, 0.036, 0.36), ink)
	for i = -1, 1 do
		patch(
			"Stripe",
			cf(0.139 * i, 0.793, 1.135) * rotate(0, -0.48, 0),
			v(0.093, 0.02, 0.253),
			if i == -1 then Color3.fromRGB(255, 181, 31) else white
		)
	end
	for _, side in { -1, 1 } do
		patch(
			"Lace",
			cf(0, -0.738, 1.135) * rotate(0, side * 0.68, 0),
			v(0.49, 0.065, 0.058),
			if look.cuff.R + look.cuff.G + look.cuff.B > 1.5 then ink else white
		)
	end

	local function piece(at: CFrame, size: Vector3, color: Color3, round: boolean?)
		if round then
			pad("Embroidery", at, size, color)
		else
			attach(makePart("Stitch", Enum.PartType.Block, size, color, material), at)
		end
	end
	local function spot(x: number, z: number): CFrame
		local n = v(x, math.sqrt(1 - x * x - z * z), z)
		local pos = n * BACK_SIZE * 0.5
		return BACK * CFrame.lookAt(pos, pos + n / BACK_SIZE, Vector3.new(0, 0, -1))
	end
	if look.motif == "Citrus" then
		piece(cf(-0.12, 0.936, 0), v(0.92, 0.105, 0.92), Color3.fromRGB(86, 166, 19), true)
		piece(cf(-0.12, 0.956, 0), v(0.8, 0.115, 0.8), Color3.fromRGB(193, 245, 52), true)
		for i = 1, 3 do
			piece(
				cf(-0.12, 1.014, 0) * CFrame.Angles(0, i * math.pi / 3, 0),
				v(0.04, 0.023, 0.8),
				Color3.fromRGB(106, 180, 24)
			)
		end
	elseif look.motif == "Star" then
		-- Two triangular halves per point make a crisp stamped star on the knuckle.
		local gold = Color3.fromRGB(255, 230, 106)
		local center = cf(-0.08, 0.975, 0)
		local medallion = makePart("StarCenter", Enum.PartType.Cylinder, v(0.101, 0.349, 0.349), gold, material)
		attach(medallion, center * CFrame.Angles(0, 0, math.pi / 2))
		for i = 1, 5 do
			local axis = center * CFrame.Angles(0, i * 2 * math.pi / 5, 0)
			for _, side in { -1, 1 } do
				local ray = makePart("StarTip", Enum.PartType.Wedge, v(0.1, 0.111, 0.31), gold, material)
				attach(ray, axis * cf(side * 0.0555, 0, -0.294) * CFrame.Angles(0, 0, side * math.pi / 2))
			end
		end
	elseif look.motif == "Nebula" then
		for i = 1, 15 do
			local x = 0.78 * math.sin(2.4 * i)
			local z = 0.55 * math.cos(1.7 * i)
			local size = if i % 3 == 0 then 0.135 else 0.077
			piece(
				spot(x, z),
				v(size, size, size * 0.6),
				if i % 3 == 0
					then Color3.fromRGB(95, 236, 255)
					elseif i % 2 == 0 then Color3.fromRGB(255, 131, 246)
					else Color3.new(1, 1, 1),
				true
			)
		end
	elseif look.motif == "Seam" then
		for i = -3, 3 do
			local angle = i * 0.19
			piece(spot(-0.54, 0.8 * math.sin(angle)), v(0.035, 0.115, 0.032), Color3.fromRGB(94, 172, 255), true)
		end
	end
	local sizes: { Vector3 } = {}
	local places: { CFrame } = table.create(#parts)
	for i, part in parts do
		sizes[i] = part.Size
		part.Parent = parent
	end
	local currentScale = 1
	local sparkles = if look.sparkles ~= nil then addSparkles(fist, look.sparkles) else nil
	local setVisible = visibility(parts)

	return {
		place = function(facing: CFrame, scale: number?)
			local factor = scale or 1
			if factor ~= currentScale then
				for i, part in parts do
					part.Size = sizes[i] * factor
					part.CastShadow = factor == 1
				end
				currentScale = factor
			end
			for i, offset in offsets do
				places[i] = facing * scaled(offset, factor)
			end
			Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
			if look.rainbow then
				local color = Color3.fromHSV((os.clock() / RAINBOW_SECONDS) % 1, 0.7, 1)
				fist.Color = color
				palm.Color = color
				fingers.Color = color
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
	local baseThickness = look.thickness
	local pieces: { BasePart } = {}
	for index = 1, count do
		local color = look.colors[(index - 1) // detail % #look.colors + 1]
		local piece = makePart(`Coil{index}`, Enum.PartType.Cylinder, Vector3.one * baseThickness, color, look.material)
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
	local previousScale = 1
	return {
		place = function(from: CFrame, length: number, scale: number?)
			local factor = scale or 1
			local thickness = baseThickness * factor
			-- (The pieces are only made longer or shorter when the spring is: a held glove just moves along with its body.)
			local resize = length ~= placed or previousScale ~= factor
			previousScale = factor
			placed = length
			local start, right, up = from.Position, from.RightVector, from.UpVector
			local step = from.LookVector * (length / count)
			local previous = start
			for index, piece in pieces do
				local bend = bends[index] * factor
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

	local function place(facing: CFrame, extension: number)
		glove.place(facing)
		-- The spring runs from just in front of the body into the cuff.
		local toStart = settings.heldDistance + extension - SPRING_START
		spring.place(facing * CFrame.new(0, 0, toStart), math.max(toStart - GloveRig.SPRING_END, 0.1))
	end

	return {
		pose = function(root: CFrame, extension: number, firstPerson: Camera?)
			local direction = PunchRules.flatDirection(root.LookVector)
			local center = PunchRules.heldPosition(root.Position, direction, settings) + direction * extension
			if firstPerson then
				-- At rest the fist occupies about a fifth of the screen height. Place the wrist below
				-- the frame, then converge on the same locked world-space endpoint as the normal rig.
				local camera = firstPerson.CFrame
				local size = firstPerson.ViewportSize
				local depth = 1.8
				local halfHeight = depth * math.tan(math.rad(firstPerson.FieldOfView) * 0.5)
				local x = halfHeight * math.min(0.64, 0.52 * size.X / math.max(1, size.Y))
				local rest = camera:PointToWorldSpace(Vector3.new(x, -0.69 * halfHeight, -depth))
				local wrist = camera:PointToWorldSpace(Vector3.new(x * 1.14, -halfHeight, -depth * 0.5))
				local progress = math.clamp(extension / settings.reach, 0, 1)
				local held = center - direction * extension
				local tip = center + (rest - held) * (1 - progress)
				local scale = math.clamp(0.21 * halfHeight, 0.1, 0.42)
				scale += (1 - scale) * progress
				-- Looking away mid-swing should never bring a locked punch through the lens.
				if (tip - camera.Position):Dot(camera.LookVector) < scale * 2.35 then
					glove.setVisible(false)
					spring.setVisible(false)
					return
				end
				local aim = CFrame.lookAt(wrist, tip, camera.UpVector)
				glove.place(aim.Rotation + tip, scale)
				spring.place(
					aim,
					math.max(0.05, (tip - wrist).Magnitude - GloveRig.SPRING_END * scale),
					math.min(scale, 0.39)
				)
				return
			end
			place(CFrame.lookAt(center, center + direction), extension)
		end,
		place = place,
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
