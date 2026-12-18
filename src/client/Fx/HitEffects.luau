--!strict

-- What every screen shows when a punch lands (the server says so through Net.hit): a comic burst where the glove met
-- the body, a ring that spreads out from it, a few sparks, a white flash on the body that was hit, and the thud of the
-- hit. A bigger hit gets a bigger burst and a louder thud (see ImpactRules). The player who was hit feels it on their
-- camera, and the one who punched feels a little of it (CameraShake).
--
-- The burst has no word yet: in the design the comic text ("POW!") is a cosmetic whose slot starts empty, so it comes
-- with the comic text sets of stage 8 (the locker and shop). `burst` can already draw one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local ImpactRules = require(ReplicatedStorage.Shared.Game.ImpactRules)
local Net = require(ReplicatedStorage.Shared.Net)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Style = require(script.Parent.Parent.UI.Style)
local CameraShake = require(script.Parent.CameraShake)

local HitEffects = {}

local BURST_FILL = Color3.fromRGB(255, 214, 40)
local BURST_CORE = Color3.fromRGB(255, 140, 30)
local WORD_COLOR = Color3.fromRGB(235, 40, 40)
local RING_COLOR = Color3.fromRGB(255, 244, 214)
local SPARK_COLOR = Color3.fromRGB(255, 226, 120)
local RING_TEXTURE = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
-- The sparks: how many, how fast they fly and how long they last (for a hit of size 1.0).
local SPARKS = 8
local SPARK_SPEED = NumberRange.new(18, 28)
local SPARK_SECONDS = NumberRange.new(0.2, 0.35)
local SPARK_STUDS = 0.9
-- The burst is drawn tilted by up to this many degrees either way, and the word by a little less, so no two look alike.
local BURST_TILT = 20
local WORD_TILT = 12
-- A burst further away than this is not drawn.
local BURST_MAX_DISTANCE = 250

local function square(size: number, rotation: number, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(size, size)
	frame.Rotation = rotation
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	return frame
end

-- The comic burst: an eight-pointed star (two squares, one turned) with a dark edge and an orange middle, and the word
-- on top if there is one. It pops up, stays a moment and shrinks away.
local function burst(place: Attachment, scale: number, word: string?, random: Random)
	local settings = Config.effects
	local studs = settings.burstStuds * scale
	local gui = Instance.new("BillboardGui")
	gui.Name = "HitBurst"
	gui.Size = UDim2.fromScale(studs, studs)
	-- Drawn in the world, not on top of it: a billboard on top of everything did not show at all in Studio.
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = BURST_MAX_DISTANCE
	gui.ResetOnSpawn = false

	local star = Instance.new("Frame")
	star.Name = "Star"
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.5)
	star.Size = UDim2.fromScale(1, 1)
	star.BackgroundTransparency = 1
	star.Rotation = random:NextNumber(-BURST_TILT, BURST_TILT)
	local pop = Instance.new("UIScale")
	pop.Scale = 0.2
	pop.Parent = star
	for _, rotation in { 0, 45 } do
		square(0.72, rotation, Style.OUTLINE, 1).Parent = star
		square(0.62, rotation, BURST_FILL, 2).Parent = star
		square(0.34, rotation + 22.5, BURST_CORE, 3).Parent = star
	end

	if word ~= nil then
		local label = Instance.new("TextLabel")
		label.Name = "Word"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(1.15, 0.42)
		label.Rotation = random:NextNumber(-WORD_TILT, WORD_TILT) - star.Rotation
		label.BackgroundTransparency = 1
		label.FontFace = Style.COMIC
		label.Text = string.upper(word)
		label.TextColor3 = WORD_COLOR
		label.TextScaled = true
		label.ZIndex = 4
		local stroke = Instance.new("UIStroke")
		stroke.Color = Style.OUTLINE
		stroke.Thickness = 3
		stroke.Parent = label
		label.Parent = star
	end
	star.Parent = gui
	gui.Parent = place

	local grow = TweenService:Create(
		pop,
		TweenInfo.new(settings.burstInSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	)
	grow:Play()
	task.delay(settings.burstInSeconds + settings.burstHoldSeconds, function()
		TweenService:Create(
			pop,
			TweenInfo.new(settings.burstOutSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Scale = 0 }
		):Play()
	end)
end

-- The ring that spreads out from the hit (always facing the camera), and the sparks that fly off it.
local function ring(place: Attachment, scale: number)
	local settings = Config.effects
	local wave = Instance.new("ParticleEmitter")
	wave.Name = "HitRing"
	wave.Texture = RING_TEXTURE
	wave.Color = ColorSequence.new(RING_COLOR)
	wave.LightEmission = 0.6
	wave.Rate = 0
	wave.Speed = NumberRange.new(0)
	wave.Lifetime = NumberRange.new(settings.ringSeconds)
	wave.LockedToPart = true
	wave.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, settings.ringStuds * scale),
	})
	wave.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	wave.Parent = place
	wave:Emit(1)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "HitSparks"
	sparks.Texture = SPARK_TEXTURE
	sparks.Color = ColorSequence.new(SPARK_COLOR)
	sparks.LightEmission = 1
	sparks.Rate = 0
	sparks.Speed = NumberRange.new(SPARK_SPEED.Min * scale, SPARK_SPEED.Max * scale)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 4
	sparks.Lifetime = SPARK_SECONDS
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, SPARK_STUDS * scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Parent = place
	sparks:Emit(SPARKS)
end

-- The body that was hit flashes white for a moment.
local function flash(victim: Model)
	local highlight = Instance.new("Highlight")
	highlight.Name = "HitFlash"
	highlight.FillColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.2
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = victim
	highlight.Parent = victim
	task.delay(Config.effects.flashSeconds, function()
		highlight:Destroy()
	end)
end

-- Where the glove met the body: on the side of the body that faced the puncher.
local function impactPoint(attacker: number, position: Vector3): Vector3
	local body = Bodies.find(attacker)
	local root = if body ~= nil then body:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return position
	end
	local direction = PunchRules.flatDirection(position - root.Position)
	return position - direction * Config.glove.bodyRadius
end

-- Starts showing hits. `shakeOn` is the player's Screen shake switch.
function HitEffects.start(shakeOn: () -> boolean)
	local camera = CameraShake.start(shakeOn)
	local random = Random.new()
	local settings = Config.impact
	local effects = Config.effects

	Net.hit:connect(function(attacker: number, victim: Model, position: Vector3, damageAfter: number)
		local size = ImpactRules.size(damageAfter, settings)
		local scale = ImpactRules.drawScale(size)
		local point = impactPoint(attacker, position)

		local place = Instance.new("Attachment")
		place.Name = "HitEffect"
		place.Parent = Workspace.Terrain
		place.WorldPosition = point
		burst(place, scale, nil, random)
		ring(place, scale)
		local lasts = math.max(
			effects.burstInSeconds + effects.burstHoldSeconds + effects.burstOutSeconds,
			effects.ringSeconds,
			SPARK_SECONDS.Max
		)
		task.delay(lasts + 0.1, function()
			place:Destroy()
		end)

		if victim.Parent ~= nil then
			flash(victim)
		end
		Sfx.playAt("Hit", point, ImpactRules.loudness(size, settings))

		local me = Players.LocalPlayer
		if victim == me.Character then
			camera.feel(size, 1)
		elseif attacker == me.UserId then
			camera.feel(size, settings.attackerShare)
		end
	end)
end

return HitEffects
