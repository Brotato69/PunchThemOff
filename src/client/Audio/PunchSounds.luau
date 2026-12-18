--!strict

-- The sounds of a punch, heard in the world: a whoosh as the glove shoots out, and the spring's boing as it snaps back
-- (when the glove is out furthest, Config.glove.extendTime later, where the glove is then).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local Sfx = require(script.Parent.Sfx)

local PunchSounds = {}

-- Plays the sounds of a punch that `character` just started.
function PunchSounds.play(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local start = root.Position
	local direction = PunchRules.flatDirection(root.CFrame.LookVector)
	Sfx.playAt("Whoosh", start)
	task.delay(Config.glove.extendTime, function()
		Sfx.playAt("Boing", start + direction * Config.glove.reach)
	end)
end

return PunchSounds
