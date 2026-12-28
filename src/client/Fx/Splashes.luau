--!strict

-- A big splash when someone lands in the water: drops flying up, a burst of spray, a patch of foam spreading on the
-- surface, and the splash sound, in the splash effect of the player who fell in (dummies and test fighters have the
-- default one). Every screen watches every body (players and dummies) and splashes the moment its feet go below the
-- water's surface, using the same rule the server uses to put a player out (WaterRules), so the splash comes when the
-- fall counts. A body bobbing at the surface splashes at most once in a while (Config.effects.splashCooldown). Only
-- the look happens here: the server alone decides who is out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)
local Sfx = require(script.Parent.Parent.Audio.Sfx)

local Splashes = {}

local DROP_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
-- The spray: how many puffs, how fast they rise and how wide they grow.
local SPRAY_PUFFS = 8
local SPRAY_SPEED = NumberRange.new(2, 6)
local SPRAY_STUDS = 7
-- The drops, at their biggest.
local DROP_STUDS = 1.1
-- How see-through the foam is when it appears (it fades to nothing), and how thick it is.
local FOAM_START_TRANSPARENCY = 0.15
local FOAM_THICKNESS = 0.2
-- The sparkles of the flashier splash effects: how many, how fast they rise and how big they start.
local SPARKLES = 24
local SPARKLE_SPEED = NumberRange.new(4, 12)
local SPARKLE_STUDS = 0.9

local function emitter(place: Attachment, name: string): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Texture = DROP_TEXTURE
	made.Rate = 0
	made.LightInfluence = 0.6
	made.Parent = place
	return made
end

-- The splash at a point on the water's surface, in this splash effect.
local function splash(at: Vector3, look: Catalogue.SplashLook)
	local settings = Config.effects
	local place = Instance.new("Attachment")
	place.Name = "Splash"
	place.Parent = Workspace.Terrain
	place.WorldPosition = at

	-- Drops thrown up and out, falling back down.
	local drops = emitter(place, "Drops")
	drops.Color = ColorSequence.new(look.drops, look.dropsFade)
	local upSpeed = math.sqrt(2 * Workspace.Gravity * settings.splashHeight)
	drops.Speed = NumberRange.new(upSpeed * 0.6, upSpeed)
	drops.SpreadAngle = Vector2.new(25, 25)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Acceleration = Vector3.new(0, -Workspace.Gravity, 0)
	drops.Lifetime = NumberRange.new(settings.splashSeconds * 0.6, settings.splashSeconds)
	drops.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, DROP_STUDS),
		NumberSequenceKeypoint.new(1, DROP_STUDS * 0.4),
	})
	drops.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	drops:Emit(settings.splashDrops)
	if look.crown or look.bubbles then
		for i = 1, 10 do
			local angle = i * math.pi / 5
			local axis = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local bead = Instance.new("Part")
			bead.Name = if look.bubbles then "Bubble" else "Crown"
			bead.Anchored = true
			bead.CanCollide = false
			bead.CanQuery = false
			bead.CanTouch = false
			bead.CastShadow = false
			bead.Material = Enum.Material.SmoothPlastic
			bead.Color = if i % 2 == 0 then look.drops else look.dropsFade
			bead.Transparency = if look.bubbles then 0.28 else 0.12
			bead.Size = Vector3.one * (0.53 + i % 3 * 0.19)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = bead
			local start = at + axis * 1.1
			bead.CFrame = CFrame.lookAt(start, start + axis) * CFrame.Angles(-0.45, 0, 0)
			bead.Parent = Workspace
			local target = at + axis * (2 + i % 3 * 0.6) + Vector3.yAxis * (if look.bubbles then 2 + i % 4 else 1.1)
			TweenService
				:Create(bead, TweenInfo.new(settings.splashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = target,
					Size = if look.bubbles then bead.Size * 1.4 else Vector3.new(0.45, 3 + i % 3, 0.53),
					Transparency = 1,
				})
				:Play()
			game:GetService("Debris"):AddItem(bead, settings.splashSeconds + 0.1)
		end
	end

	-- A burst of spray at the surface.
	local spray = emitter(place, "Spray")
	spray.Color = ColorSequence.new(look.spray)
	spray.Speed = SPRAY_SPEED
	spray.SpreadAngle = Vector2.new(80, 80)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Lifetime = NumberRange.new(settings.splashSeconds * 0.5, settings.splashSeconds * 0.8)
	spray.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, SPRAY_STUDS * 0.4),
		NumberSequenceKeypoint.new(1, SPRAY_STUDS),
	})
	spray.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	spray:Emit(SPRAY_PUFFS)

	if look.sparkles ~= nil then
		local sparkles = emitter(place, "Sparkles")
		sparkles.Texture = SPARKLE_TEXTURE
		sparkles.Color = ColorSequence.new(look.sparkles)
		sparkles.LightEmission = 1
		sparkles.LightInfluence = 0
		sparkles.Speed = SPARKLE_SPEED
		sparkles.SpreadAngle = Vector2.new(40, 40)
		sparkles.EmissionDirection = Enum.NormalId.Top
		sparkles.Acceleration = Vector3.new(0, -Workspace.Gravity * 0.25, 0)
		sparkles.Lifetime = NumberRange.new(settings.splashSeconds * 0.5, settings.splashSeconds)
		sparkles.RotSpeed = NumberRange.new(-120, 120)
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, SPARKLE_STUDS),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles:Emit(SPARKLES)
	end

	-- Foam spreading out on the surface (a flat disc lying on the water).
	local foam = Instance.new("Part")
	foam.Name = "SplashFoam"
	foam.Shape = Enum.PartType.Cylinder
	foam.Anchored = true
	foam.CanCollide = false
	foam.CanQuery = false
	foam.CanTouch = false
	foam.CastShadow = false
	foam.Material = Enum.Material.SmoothPlastic
	foam.Color = look.foam
	foam.Transparency = FOAM_START_TRANSPARENCY
	foam.Size = Vector3.new(FOAM_THICKNESS, 2, 2)
	-- A cylinder lies on its side, so it is turned to lie flat on the water.
	foam.CFrame = CFrame.new(at + Vector3.new(0, FOAM_THICKNESS / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	foam.Parent = Workspace
	local spread = settings.splashRingStuds
	TweenService:Create(
		foam,
		TweenInfo.new(settings.splashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(FOAM_THICKNESS, spread, spread), Transparency = 1 }
	):Play()

	task.delay(settings.splashSeconds + 0.2, function()
		foam:Destroy()
		place:Destroy()
	end)
	Sfx.playAt("Splash", at)
end

-- How high a body's feet are, or nil if it has no body to measure.
local function feetOf(body: Model): (number?, Vector3?)
	local root = body:FindFirstChild("HumanoidRootPart")
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return nil, nil
	end
	return WaterRules.feetHeight(root.Position.Y, root.Size.Y, AvatarGeometry.hipHeight(humanoid)), root.Position
end

function Splashes.start()
	local waterTop = Config.arena.center.Y - Config.arena.heightAboveWater
	-- Per body: whether its feet were in the water at the last look, and when it last splashed.
	local wasIn: { [Model]: boolean } = {}
	local lastSplash: { [Model]: number } = {}

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local seen: { [Model]: boolean } = {}
		for _, body in Bodies.all() do
			seen[body] = true
			local feet, root = feetOf(body)
			if feet == nil or root == nil then
				continue
			end
			local isIn = WaterRules.touches(feet, waterTop)
			-- A body seen for the first time only counts from the next look, so nobody who is already in the water
			-- splashes when this player joins.
			local before = wasIn[body]
			wasIn[body] = isIn
			if before == false and isIn then
				local last = lastSplash[body]
				if last == nil or now - last >= Config.effects.splashCooldown then
					lastSplash[body] = now
					local look = Catalogue.splashLook(Cosmetics.wornBy(Players:GetPlayerFromCharacter(body), "Splash"))
					splash(Vector3.new(root.X, waterTop, root.Z), look)
				end
			end
		end
		-- Bodies that are gone are forgotten.
		for body in wasIn do
			if not seen[body] then
				wasIn[body] = nil
				lastSplash[body] = nil
			end
		end
	end)
end

-- Practice dummy is not an avatar; reuse the existing game splash and its settings-controlled sound.
function Splashes.practice(at: Vector3)
	splash(at, Catalogue.splashLook(Cosmetics.wornBy(nil, "Splash")))
end

return Splashes
