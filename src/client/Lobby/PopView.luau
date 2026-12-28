--!strict

-- Shows the pops of Punch-a-Pop on this screen. The server only says until when each pop is up, and whether it is golden
-- (ParkRules' attributes); here they shoot up out of their holes, sink back, turn gold and look at the player's camera,
-- every frame, by the server's clock. A golden one shines and sparkles while it is up. Pops that are down are not drawn.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)

local PopView = {}

type Pop = {
	-- Its parts, where each is from the middle of its foot, and the ones that turn gold.
	parts: { BasePart },
	offsets: { CFrame },
	skin: { BasePart },
	red: Color3,
	-- Where its foot is while it is up.
	home: Vector3,
	upUntil: number,
	golden: boolean,
	-- How far it is out of its hole right now (0 down, 1 up).
	out: number,
	-- What a golden one gets while it is up.
	shine: { Instance },
	stopWatching: () -> (),
}

local GOLD = Color3.fromRGB(255, 200, 30)
local GLOW = Color3.fromRGB(255, 240, 170)
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- A pop's face looks to the south of its model.
local FACE = CFrame.Angles(0, math.pi, 0)

local function numberOf(model: Model, attribute: string): number
	local value = model:GetAttribute(attribute)
	return if typeof(value) == "number" then value else 0
end

-- The shine of a golden pop: a bright edge, light on the field around it, and sparkles.
local function makeShine(model: Model, on: BasePart): { Instance }
	local edge = Instance.new("Highlight")
	edge.FillTransparency = 1
	edge.OutlineColor = GLOW
	edge.OutlineTransparency = 0.1
	edge.DepthMode = Enum.HighlightDepthMode.Occluded
	edge.Adornee = model
	edge.Parent = model
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Brightness = 3
	light.Range = 11
	light.Parent = on
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = SPARKLE
	sparkles.Color = ColorSequence.new(GOLD, GLOW)
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkles.LightEmission = 0.8
	sparkles.Rate = 18
	sparkles.Lifetime = NumberRange.new(0.4, 0.8)
	sparkles.Speed = NumberRange.new(4, 8)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = on
	return { edge, light, sparkles } :: { Instance }
end

function PopView.start()
	local pops: { [Model]: Pop } = {}
	local movedParts: { BasePart } = {}
	local movedFrames: { CFrame } = {}

	local function setDrawn(pop: Pop, drawn: boolean)
		for _, part in pop.parts do
			part.LocalTransparencyModifier = if drawn then 0 else 1
		end
	end

	local function dull(pop: Pop)
		for _, piece in pop.shine do
			piece:Destroy()
		end
		table.clear(pop.shine)
	end

	-- Paints a pop that is about to come up red or gold.
	local function dress(model: Model, pop: Pop)
		dull(pop)
		for _, part in pop.skin do
			part.Color = if pop.golden then GOLD else pop.red
		end
		local body = pop.skin[1] :: BasePart?
		if pop.golden and body ~= nil then
			pop.shine = makeShine(model, body)
		end
	end

	local function untrack(model: Instance)
		local pop = pops[model :: Model]
		if pop ~= nil then
			pops[model :: Model] = nil
			pop.stopWatching()
			dull(pop)
		end
	end

	local function track(instance: Instance)
		if not instance:IsA("Model") or pops[instance] ~= nil then
			return
		end
		local model: Model = instance
		local pivot = model:GetPivot()
		local pop: Pop = {
			parts = {},
			offsets = {},
			skin = {},
			red = Color3.new(1, 0, 0),
			home = pivot.Position + Vector3.yAxis * ParkRules.DEPTH,
			upUntil = numberOf(model, ParkRules.UP_UNTIL_ATTRIBUTE),
			golden = model:GetAttribute(ParkRules.GOLDEN_ATTRIBUTE) == true,
			out = 0,
			shine = {},
			stopWatching = function() end,
		}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(pop.parts, part)
				table.insert(pop.offsets, pivot:ToObjectSpace(part.CFrame))
				if part.Name == ParkRules.SKIN then
					table.insert(pop.skin, part)
					pop.red = part.Color
				end
			end
		end
		local watch = model:GetAttributeChangedSignal(ParkRules.UP_UNTIL_ATTRIBUTE):Connect(function()
			pop.upUntil = numberOf(model, ParkRules.UP_UNTIL_ATTRIBUTE)
			pop.golden = model:GetAttribute(ParkRules.GOLDEN_ATTRIBUTE) == true
			if pop.upUntil > 0 then
				dress(model, pop)
			end
		end)
		pop.stopWatching = function()
			watch:Disconnect()
		end
		setDrawn(pop, false)
		if pop.golden and pop.upUntil > 0 then
			dress(model, pop)
		end
		pops[model] = pop
	end

	CollectionService:GetInstanceAddedSignal(ParkRules.POP_TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(ParkRules.POP_TAG):Connect(untrack)
	for _, model in CollectionService:GetTagged(ParkRules.POP_TAG) do
		track(model)
	end

	RunService.RenderStepped:Connect(function(seconds: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local eye = camera.CFrame.Position
		local now = Workspace:GetServerTimeNow()
		table.clear(movedParts)
		table.clear(movedFrames)
		for _, pop in pops do
			local isUp = ParkRules.isUp(pop.upUntil, now)
			if not isUp and pop.out <= 0 then
				continue
			end
			local wasOut = pop.out
			pop.out = ParkRules.move(wasOut, isUp, seconds)
			if wasOut <= 0 then
				setDrawn(pop, true)
			elseif pop.out <= 0 then
				setDrawn(pop, false)
				dull(pop)
			end
			local foot = pop.home - Vector3.yAxis * ParkRules.drop(pop.out)
			local toward = Vector3.new(eye.X, foot.Y, eye.Z)
			local frame = if (toward - foot).Magnitude > 0.1
				then CFrame.lookAt(foot, toward) * FACE
				else CFrame.new(foot)
			for index, part in pop.parts do
				table.insert(movedParts, part)
				table.insert(movedFrames, frame * pop.offsets[index])
			end
		end
		if #movedParts > 0 then
			Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return PopView
