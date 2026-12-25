--!strict

-- Finds the body that belongs to an id: a player's character, or a dummy that carries the id (a test fighter, see
-- Damages.BODY_ID_ATTRIBUTE). Also lists every body, and says whether one is alive and whole. Works on the server and
-- on every screen.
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

-- Every body that is in the world right now and can be punched: the players' characters, the dummies and the test
-- fighters.
--
-- What a screen draws on bodies (gloves, damage labels, splashes) goes through this list every frame instead of
-- waiting for signals of the bodies themselves. Roblox takes an old body out of a player's world without destroying
-- it, so a signal that still knows its own body would keep that body in the memory of the player's device for the
-- rest of their visit. And a body can come back: a device that is short of memory lets go of what is far away.
function Bodies.all(): { Model }
	local list: { Model } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil and character.Parent ~= nil then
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
