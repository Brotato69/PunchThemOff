--!strict

-- What every screen shows when gloves clash (the server says so through Net.clash): a plain white flash and white
-- sparks where the gloves met, a clank and the boing of the springs there (PunchSounds), and a small shake for each
-- player whose glove was in it (CameraShake; the Screen shake switch turns it off). No comic word, and nothing anyone
-- wears changes it. The gloves springing back are drawn by GloveView, the raised arms by ClashPose, and the hop back is
-- the server's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local PunchSounds = require(script.Parent.Parent.Audio.PunchSounds)
local CameraShake = require(script.Parent.CameraShake)

local ClashEffects = {}

local FLASH_TEXTURE = "rbxasset://textures/particles/forcefield_glow_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local WHITE = ColorSequence.new(Color3.new(1, 1, 1))

-- The flash and the sparks, at the place where the gloves met.
local function spark(place: Attachment)
	local effects = Config.effects
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "ClashFlash"
	flash.Texture = FLASH_TEXTURE
	flash.Color = WHITE
	flash.LightEmission = 1
	flash.Rate = 0
	flash.Speed = NumberRange.new(0)
	flash.Lifetime = NumberRange.new(effects.clashFlashSeconds)
	flash.LockedToPart = true
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, effects.clashFlashStuds / 2),
		NumberSequenceKeypoint.new(1, effects.clashFlashStuds),
	})
	flash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	flash.Parent = place
	flash:Emit(1)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "ClashSparks"
	sparks.Texture = SPARK_TEXTURE
	sparks.Color = WHITE
	sparks.LightEmission = 1
	sparks.Rate = 0
	sparks.Speed = NumberRange.new(effects.clashSparkSpeed / 2, effects.clashSparkSpeed)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 4
	sparks.Lifetime = NumberRange.new(effects.clashSparkSeconds / 2, effects.clashSparkSeconds)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, effects.clashSparkStuds),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Parent = place
	sparks:Emit(effects.clashSparks)
end

-- Starts showing clashes. `camera` shakes this player's view (nil: no shake).
function ClashEffects.start(camera: CameraShake.CameraShake?)
	Net.clash:connect(function(attackers: { number }, point: Vector3)
		local effects = Config.effects
		local place = Instance.new("Attachment")
		place.Name = "ClashEffect"
		place.Parent = Workspace.Terrain
		place.WorldPosition = point
		spark(place)
		task.delay(math.max(effects.clashFlashSeconds, effects.clashSparkSeconds) + 0.1, function()
			place:Destroy()
		end)

		local characters: { Model } = {}
		for _, id in attackers do
			local character = Bodies.find(id)
			if character ~= nil then
				table.insert(characters, character)
			end
		end
		PunchSounds.clash(point, characters)

		if camera ~= nil and table.find(attackers, Players.LocalPlayer.UserId) ~= nil then
			camera.feel(Config.impact.clashSize, 1)
		end
	end)
end

return ClashEffects
