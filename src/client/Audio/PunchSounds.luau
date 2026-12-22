--!strict

-- The sounds of a punch, heard in the world: a whoosh as the glove shoots out, and the spring's boing as it snaps back
-- (when the glove is out furthest, Config.glove.extendTime later, where the glove is then). When gloves clash, a clank
-- where they met and the boing right away, as the gloves snap back there; their punches' own boings are not played.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local Sfx = require(script.Parent.Sfx)

local PunchSounds = {}

-- The boing still to come of each character's punch. Each one takes itself out when it plays.
local pendingBoings: { [Model]: thread } = {}

-- Plays the sounds of a punch that `character` just started.
function PunchSounds.play(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local start = root.Position
	local direction = PunchRules.flatDirection(root.CFrame.LookVector)
	Sfx.playAt("Whoosh", start)
	local earlier = pendingBoings[character]
	if earlier ~= nil then
		task.cancel(earlier)
	end
	pendingBoings[character] = task.delay(Config.glove.extendTime, function()
		pendingBoings[character] = nil
		Sfx.playAt("Boing", start + direction * Config.glove.reach)
	end)
end

-- Plays the sounds of a glove clash at `point`, where the gloves of these characters met.
function PunchSounds.clash(point: Vector3, characters: { Model })
	for _, character in characters do
		local pending = pendingBoings[character]
		if pending ~= nil then
			pendingBoings[character] = nil
			task.cancel(pending)
		end
	end
	Sfx.playAt("Clank", point)
	Sfx.playAt("Boing", point)
end

return PunchSounds
