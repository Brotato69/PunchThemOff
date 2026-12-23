--!strict

-- Finds the body that belongs to an id: a player's character, or a dummy that carries the id (a test fighter, see
-- Damages.BODY_ID_ATTRIBUTE). Also says whether a body is alive and whole. Works on the server and on every screen.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Damages = require(script.Parent.Damages)

local Bodies = {}

function Bodies.find(userId: number): Model?
	local player = Players:GetPlayerByUserId(userId)
	if player ~= nil then
		return player.Character
	end
	local id = tostring(userId)
	for _, tagged in CollectionService:GetTagged(Damages.PUNCHABLE_TAG) do
		if tagged:IsA("Model") and tagged:GetAttribute(Damages.BODY_ID_ATTRIBUTE) == id then
			return tagged
		end
	end
	return nil
end

-- The Humanoid and the root part of a body that is in the world and alive. Nil for anything else: no body at all, one
-- that is dead or was taken away, or one that lost its root part.
function Bodies.living(body: Model?): (Humanoid?, BasePart?)
	if body == nil or body.Parent == nil then
		return nil, nil
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	return humanoid, root
end

return Bodies
