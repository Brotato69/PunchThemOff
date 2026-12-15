--!strict

-- The look of one glove: a red boxing glove with a white cuff on a zigzag metal spring, held in front of the chest.
-- Built from plain parts on each screen (nothing is sent over the network) and posed every frame by GloveView.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

local GloveRig = {}

local GLOVE_COLOR = Color3.fromRGB(226, 38, 44)
local CUFF_COLOR = Color3.fromRGB(250, 250, 250)
local SPRING_COLOR = Color3.fromRGB(190, 196, 206)
-- How many straight pieces the zigzag spring is made of, and how far it zigzags to each side, in studs.
local COILS = 10
local ZIGZAG = 0.6
-- How far in front of the body's middle the spring starts, and how far behind the glove's middle it ends, in studs.
local SPRING_START = 0.3
local SPRING_END = 1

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

-- Builds a glove into `parent`.
function GloveRig.new(parent: Instance): GloveRig
	local glove = Config.glove
	local model = Instance.new("Model")
	model.Name = "Glove"

	local fist = makePart("Fist", Enum.PartType.Ball, Vector3.new(2, 2, 2), GLOVE_COLOR, Enum.Material.SmoothPlastic)
	local thumb = makePart("Thumb", Enum.PartType.Ball, Vector3.one * 0.9, GLOVE_COLOR, Enum.Material.SmoothPlastic)
	local cuff =
		makePart("Cuff", Enum.PartType.Cylinder, Vector3.new(0.6, 1.5, 1.5), CUFF_COLOR, Enum.Material.SmoothPlastic)
	fist.Parent = model
	thumb.Parent = model
	cuff.Parent = model
	local coils: { Part } = {}
	for index = 1, COILS do
		local coil =
			makePart(`Coil{index}`, Enum.PartType.Block, Vector3.new(0.28, 0.28, 1), SPRING_COLOR, Enum.Material.Metal)
		coil.CastShadow = false
		coil.Parent = model
		table.insert(coils, coil)
	end
	local parts: { BasePart } = { fist, thumb, cuff }
	for _, coil in coils do
		table.insert(parts, coil)
	end
	model.Parent = parent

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

			local start = root.Position + Vector3.new(0, glove.heldHeight, 0) + direction * SPRING_START
			local finish = center - direction * SPRING_END
			local length = math.max((finish - start):Dot(direction), 0.1)
			local previous = start
			for index, coil in coils do
				local nextPoint = if index == COILS
					then finish
					else start + direction * (length * index / COILS) + side * (ZIGZAG * (if index % 2 == 0
						then -1
						else 1))
				local middle = (previous + nextPoint) / 2
				coil.Size = Vector3.new(0.28, 0.28, (nextPoint - previous).Magnitude)
				coil.CFrame = CFrame.lookAt(middle, nextPoint)
				previous = nextPoint
			end
		end,
		setVisible = function(visible: boolean)
			for _, part in parts do
				part.Transparency = if visible then 0 else 1
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

return GloveRig
