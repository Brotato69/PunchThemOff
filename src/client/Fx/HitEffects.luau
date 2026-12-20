--!strict

-- What every screen shows when a punch lands (the server says so through Net.hit): a comic burst where the glove met
-- the body, a ring that spreads out from it, a few sparks, a white flash on the body that was hit, and the thud of the
-- hit. A bigger hit gets a bigger burst and a louder thud (see ImpactRules). The player who was hit feels it on their
-- camera, and the one who punched feels a little of it (CameraShake).
--
-- The burst and the ring are drawn in the hit effect the puncher wears, and the word on the burst comes from their
-- comic text set: its light, medium or heavy word by the damage after the hit. That slot starts empty, so a puncher
-- without a set shows no word (see Catalogue).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local ImpactRules = require(ReplicatedStorage.Shared.Game.ImpactRules)
local Net = require(ReplicatedStorage.Shared.Net)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Style = require(script.Parent.Parent.UI.Style)
local CameraShake = require(script.Parent.CameraShake)

local HitEffects = {}

local RING_TEXTURE = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
-- The sparks: how many, how fast they fly and how long they last (for a hit of size 1.0).
local SPARKS = 8
local SPARK_SPEED = NumberRange.new(18, 28)
local SPARK_SECONDS = NumberRange.new(0.2, 0.35)
local SPARK_STUDS = 0.9
-- The extra glitter of the flashier hit effects: how many pieces, how fast they fly and how long they last.
local GLITTER = 14
local GLITTER_SPEED = NumberRange.new(6, 14)
local GLITTER_SECONDS = NumberRange.new(0.5, 0.9)
local GLITTER_STUDS = 0.55
-- The colours a rainbow hit effect runs through.
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 50)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 230, 100)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(70, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
})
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

-- The comic burst: a star made of turned squares (two for eight points, more for more) with an edge, a fill and a
-- middle in the hit effect's colours, and the comic word on top if there is one. It pops up, stays a moment and shrinks
-- away.
local function burst(
	place: Attachment,
	scale: number,
	look: Catalogue.HitLook,
	word: string?,
	comic: Catalogue.ComicLook?,
	random: Random
)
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
	local squares = math.max(2, math.floor(look.points / 4))
	local step = 90 / squares
	for index = 0, squares - 1 do
		local rotation = index * step
		-- A rainbow star has a different colour on every square.
		local fill = if look.rainbow then Color3.fromHSV(index / squares, 0.75, 1) else look.fill
		square(0.72, rotation, look.edge, 1).Parent = star
		square(0.62, rotation, fill, 2).Parent = star
		square(0.34, rotation + step / 2, look.core, 3).Parent = star
	end

	if word ~= nil and comic ~= nil then
		local label = Instance.new("TextLabel")
		label.Name = "Word"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(1.15, 0.42)
		label.Rotation = random:NextNumber(-WORD_TILT, WORD_TILT) - star.Rotation
		label.BackgroundTransparency = 1
		label.FontFace = Style.COMIC
		label.Text = string.upper(word)
		label.TextColor3 = comic.color
		label.TextScaled = true
		label.ZIndex = 4
		local stroke = Instance.new("UIStroke")
		stroke.Color = comic.outline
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

-- The ring that spreads out from the hit (always facing the camera), the sparks that fly off it, and the glitter of the
-- flashier hit effects.
local function ring(place: Attachment, scale: number, look: Catalogue.HitLook)
	local settings = Config.effects
	local sparkColors = if look.rainbow then RAINBOW else ColorSequence.new(look.sparks)
	local wave = Instance.new("ParticleEmitter")
	wave.Name = "HitRing"
	wave.Texture = RING_TEXTURE
	wave.Color = ColorSequence.new(look.ring)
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
	sparks.Color = sparkColors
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

	if look.glitter then
		local glitter = Instance.new("ParticleEmitter")
		glitter.Name = "HitGlitter"
		glitter.Texture = SPARK_TEXTURE
		glitter.Color = sparkColors
		glitter.LightEmission = 1
		glitter.Rate = 0
		glitter.Speed = NumberRange.new(GLITTER_SPEED.Min * scale, GLITTER_SPEED.Max * scale)
		glitter.SpreadAngle = Vector2.new(180, 180)
		glitter.Drag = 2
		glitter.Acceleration = Vector3.new(0, -12, 0)
		glitter.Lifetime = GLITTER_SECONDS
		glitter.RotSpeed = NumberRange.new(-180, 180)
		glitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, GLITTER_STUDS * scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		glitter.Parent = place
		glitter:Emit(GLITTER)
	end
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

		-- Drawn in what the puncher wears (a test fighter wears the defaults).
		local puncher = Players:GetPlayerByUserId(attacker)
		local look = Catalogue.hitLook(Cosmetics.wornBy(puncher, "HitEffect"))
		local comic = Catalogue.comicLook(Cosmetics.wornBy(puncher, "ComicText"))
		local word = if comic ~= nil then Cosmetics.comicWord(comic, damageAfter) else nil

		local place = Instance.new("Attachment")
		place.Name = "HitEffect"
		place.Parent = Workspace.Terrain
		place.WorldPosition = point
		burst(place, scale, look, word, comic, random)
		ring(place, scale, look)
		local lasts = math.max(
			effects.burstInSeconds + effects.burstHoldSeconds + effects.burstOutSeconds,
			effects.ringSeconds,
			SPARK_SECONDS.Max,
			if look.glitter then GLITTER_SECONDS.Max else 0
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
