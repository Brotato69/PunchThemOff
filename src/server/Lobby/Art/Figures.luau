--!strict

-- The characters of the lobby: the angry red pops of Punch-a-Pop, and what the training dummies and the hopping dummies
-- wear. A dummy's clothes are looks only: they weigh nothing, and punches only notice the body under them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Shapes = require(script.Parent.Shapes)

local Figures = {}

-- The colours of a dummy's body and of its shirt and shorts, and of a golden one.
Figures.DUMMY_SKIN = Shapes.ORANGE
Figures.DUMMY_SHIRT = Shapes.TEAL
Figures.GOLD = Shapes.GOLD

-- A pop: how wide it is, how high it stands out of its hole, and how much of that is its round top, in studs.
local POP_WIDTH = 3.2
local POP_HEIGHT = 3.9
local POP_DOME = 1.15
-- It goes on this far below the floor, so its hole looks filled while it is up.
local POP_BELOW = 1.5
-- Where its eyes are: above the floor, and how far around its front to either side (degrees).
local EYE_HEIGHT = 2.3
local EYE_TURN = 15

-- The body parts a dummy's shirt covers. Everything else is skin.
local SHIRT = { UpperTorso = true, LowerTorso = true }
-- Its shorts go around the tops of its legs, this much wider than those. (They are separate pieces, because Roblox
-- draws all of a leg in one colour.)
local SHORTS = { "LeftUpperLeg", "RightUpperLeg" }
local SHORTS_SIZE = Vector3.new(1.08, 1.02, 1.08)

-- A dummy's face, in shares of the size of its head: its eyes (how wide and high, how far to either side and up), and
-- its smile, an arc of a circle this wide around a point this far up, this far to either side of its lowest point
-- (degrees), and this thick.
local EYE = Vector2.new(0.13, 0.25)
local EYE_X = 0.125
local EYE_Y = 0.165
local SMILE = 0.4
local SMILE_Y = 0.02
local SMILE_ARC = 62
local SMILE_THICK = 0.055
local SMILE_STEPS = 6
-- Its headband: how high and wide it is, and how far up.
local BAND = Vector2.new(0.13, 1.05)
local BAND_Y = 0.345

-- One pop. Its pivot is its foot, in the middle of its hole, and it looks to the south. PopView moves, turns and paints it
-- on every screen.
function Figures.pop(foot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "Pop"
	local base = CFrame.lookAt(foot, foot + Vector3.zAxis)
	local side = POP_HEIGHT - POP_DOME
	local body = Shapes.disc(POP_WIDTH, side + POP_BELOW, foot + Vector3.yAxis * ((side - POP_BELOW) / 2), Shapes.RED)
	local dome = Shapes.oval(
		Vector3.new(POP_WIDTH, POP_DOME * 2, POP_WIDTH),
		CFrame.new(foot + Vector3.yAxis * side),
		Shapes.RED
	)
	Shapes.place(model, ParkRules.SKIN, body, dome)

	local front = -POP_WIDTH / 2
	for _, x in { -1, 1 } do
		-- (The face follows the round front.)
		local round = CFrame.Angles(0, math.rad(-x * EYE_TURN), 0)
		local eye = base * CFrame.new(0, EYE_HEIGHT, 0) * round * CFrame.new(0, 0, front)
		Shapes.place(
			model,
			"Face",
			Shapes.oval(Vector3.new(0.34, 0.62, 0.12), eye, Shapes.INK),
			Shapes.block(
				Vector3.new(0.72, 0.2, 0.14),
				eye * CFrame.new(-x * 0.02, 0.5, 0) * CFrame.Angles(0, 0, math.rad(x * 27)),
				Shapes.INK
			)
		)
	end
	-- The light on its forehead.
	local shine = Shapes.oval(
		Vector3.new(0.62, 0.34, 0.1),
		base
			* CFrame.new(0, side + 0.42, 0)
			* CFrame.Angles(math.rad(-40), math.rad(-24), 0)
			* CFrame.new(0, 0, front * 0.985),
		Shapes.WHITE
	)
	shine.Transparency = 0.35
	Shapes.place(model, "Shine", shine)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CastShadow = part == body
		end
	end
	model.WorldPivot = CFrame.new(foot)
	-- (A screen gets a pop with all its parts at once, or not at all.)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return model
end

-- Fixes a piece of clothing to a body part, without weight.
local function wear(part: BasePart, on: BasePart, frame: CFrame, name: string)
	part.Name = name
	part.Anchored = false
	part.CFrame = on.CFrame * frame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = on
	weld.Part1 = part
	weld.Parent = part
	part.Parent = on.Parent
end

-- The smile of a dummy, for a head one stud wide around the middle of the world that looks to the north. Waits while
-- Roblox works it out.
function Figures.smile(): PartOperation
	local function at(step: number): Vector3
		local angle = math.rad(SMILE_ARC * (2 * step / SMILE_STEPS - 1))
		local x = math.sin(angle) * SMILE / 2
		-- (The head is round, so its corners lie further back.)
		return Vector3.new(x, SMILE_Y - math.cos(angle) * SMILE / 2, -math.sqrt(0.25 - x * x))
	end
	local pieces: { BasePart } = {}
	for step = 1, SMILE_STEPS do
		local from, to = at(step - 1), at(step)
		-- (They reach a little into each other, so no gap shows in the bend.)
		local more = (to - from).Unit * SMILE_THICK * 0.2
		table.insert(pieces, Shapes.beam(from - more, to + more, SMILE_THICK, Shapes.INK))
	end
	return Shapes.join("Smile", pieces)
end

-- Dresses a dummy (see Dummy.build): a cheerful face, a shirt and shorts, a headband and the glove on its chest. A golden
-- one is gold all over, shines and sparkles. No name stands over its head.
function Figures.dressDummy(body: Model, golden: boolean, glove: PartOperation, smile: PartOperation)
	-- (Roblox would paint whole legs in one colour with these.)
	local colors = body:FindFirstChildOfClass("BodyColors")
	if colors ~= nil then
		colors:Destroy()
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") then
			part.Color = if golden
				then Figures.GOLD
				elseif SHIRT[part.Name] then Figures.DUMMY_SHIRT
				else Figures.DUMMY_SKIN
		end
	end
	if not golden then
		for _, name in SHORTS do
			local leg = body:FindFirstChild(name)
			if leg ~= nil and leg:IsA("BasePart") then
				local short = leg:Clone()
				short:ClearAllChildren()
				short.Size = leg.Size * SHORTS_SIZE
				short.Color = Figures.DUMMY_SHIRT
				short.Material = Enum.Material.SmoothPlastic
				Shapes.harmless(short)
				wear(short, leg, CFrame.identity, "Shorts")
			end
		end
	end
	local head = body:FindFirstChild("Head")
	if head ~= nil and head:IsA("BasePart") then
		local size = head.Size.Y
		local width = math.max(head.Size.X, head.Size.Z)
		local band =
			Shapes.disc(width * BAND.Y, size * BAND.X, Vector3.zero, if golden then Shapes.RED else Shapes.TEAL)
		wear(band, head, CFrame.new(0, size * BAND_Y, 0) * CFrame.Angles(0, 0, math.rad(90)), "Headband")
		-- The face Roblox gives a head sits half under the band: this one takes its place.
		if head:IsA("MeshPart") then
			head.TextureID = ""
		end
		for _, side in { -1, 1 } do
			local x = side * EYE_X
			local spot = Vector3.new(x, EYE_Y, -math.sqrt(0.25 - x * x) + 0.01) * size
			local eye = Shapes.oval(Vector3.new(EYE.X, EYE.Y, 0.05) * size, CFrame.identity, Shapes.INK)
			wear(eye, head, CFrame.new(spot) * CFrame.Angles(0, math.rad(-side * 14), 0), "Eye")
		end
		local mouth = Shapes.stamp(smile, CFrame.identity, size)
		wear(mouth, head, mouth.CFrame, "Smile")
	end
	local chest = body:FindFirstChild("UpperTorso")
	if chest ~= nil and chest:IsA("BasePart") then
		local badge = Shapes.stamp(glove, CFrame.identity, 0.5)
		-- (The glove lies flat, its front up: on the chest it looks forward.)
		local home = badge.CFrame
		local frame = CFrame.new(0, 0.05, -chest.Size.Z / 2 - 0.02)
			* CFrame.Angles(0, math.rad(180), 0)
			* CFrame.Angles(0, 0, math.rad(-38))
			* CFrame.Angles(math.rad(90), 0, 0)
		wear(badge, chest, frame * home, "Glove")
	end
	if golden and chest ~= nil and chest:IsA("BasePart") then
		local light = Instance.new("PointLight")
		light.Color = Shapes.GOLD
		light.Brightness = 2
		light.Range = 9
		light.Parent = chest
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "GoldSparkles"
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = ColorSequence.new(Shapes.GOLD, Shapes.CREAM)
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		sparkles.LightEmission = 0.8
		sparkles.Rate = 14
		sparkles.Lifetime = NumberRange.new(0.6, 1.1)
		sparkles.Speed = NumberRange.new(2, 5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = chest
	end
end

return Figures
