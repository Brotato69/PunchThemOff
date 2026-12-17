--!strict

-- Finds the body that belongs to an id: a player's character, or a dummy that carries the id (a test fighter, see
-- Damages.BODY_ID_ATTRIBUTE). Works on the server and on every screen.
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

return Bodies
