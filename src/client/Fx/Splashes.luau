--!strict

-- A big splash when someone lands in the water: drops flying up, a burst of spray, a patch of foam spreading on the
-- surface, and the splash sound. Every screen watches every body (players and dummies) and splashes the moment its
-- feet go below the water's surface, using the same rule the server uses to put a player out (WaterRules), so the
-- splash comes when the fall counts. A body bobbing at the surface splashes at most once in a while
-- (Config.effects.splashCooldown). Only the look happens here: the server alone decides who is out.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)
local Sfx = require(script.Parent.Parent.Audio.Sfx)

local Splashes = {}

local DROP_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local WATER_WHITE = Color3.fromRGB(235, 248, 255)
local WATER_BLUE = Color3.fromRGB(150, 210, 245)
local FOAM_COLOR = Color3.fromRGB(240, 250, 255)
-- The spray: how many puffs, how fast they rise and how wide they grow.
local SPRAY_PUFFS = 8
local SPRAY_SPEED = NumberRange.new(2, 6)
local SPRAY_STUDS = 7
-- The drops, at their biggest.
local DROP_STUDS = 1.1
-- How see-through the foam is when it appears (it fades to nothing), and how thick it is.
local FOAM_START_TRANSPARENCY = 0.15
local FOAM_THICKNESS = 0.2

local function emitter(place: Attachment, name: string): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Texture = DROP_TEXTURE
	made.Rate = 0
	made.LightInfluence = 0.6
	made.Parent = place
	return made
end

-- The splash at a point on the water's surface.
local function splash(at: Vector3)
	local settings = Config.effects
	local place = Instance.new("Attachment")
	place.Name = "Splash"
	place.Parent = Workspace.Terrain
	place.WorldPosition = at

	-- Drops thrown up and out, falling back down.
	local drops = emitter(place, "Drops")
	drops.Color = ColorSequence.new(WATER_WHITE, WATER_BLUE)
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

	-- A burst of white spray at the surface.
	local spray = emitter(place, "Spray")
	spray.Color = ColorSequence.new(WATER_WHITE)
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
	foam.Color = FOAM_COLOR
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
	return WaterRules.feetHeight(root.Position.Y, root.Size.Y, humanoid.HipHeight), root.Position
end

function Splashes.start()
	local waterTop = Config.arena.center.Y - Config.arena.heightAboveWater
	-- Per body: whether its feet were in the water at the last look, and when it last splashed.
	local wasIn: { [Model]: boolean } = {}
	local lastSplash: { [Model]: number } = {}

	local function bodies(): { Model }
		local list: { Model } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character ~= nil then
				table.insert(list, character)
			end
		end
		for _, tagged in CollectionService:GetTagged(Damages.PUNCHABLE_TAG) do
			if tagged:IsA("Model") then
				table.insert(list, tagged)
			end
		end
		return list
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local seen: { [Model]: boolean } = {}
		for _, body in bodies() do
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
					splash(Vector3.new(root.X, waterTop, root.Z))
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

return Splashes
