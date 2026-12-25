--!strict

-- Sets what the player's own character does by itself. The server sets the same on its copy of the character, but Roblox
-- does not pass that on, and the computer that moves a character is the one that decides.
--
-- 1. It never climbs (see Climbing).
-- 2. It does not fall over stiffly right after it stood up from a knock-down. The server does the standing up, and once
--    it gives the character back it is this computer that decides how the character reacts to landing. So the server
--    marks the character while it is standing up and settling (see `Ragdoll.RECOVERING_ATTRIBUTE`), and falling over
--    stays switched off here for as long as the mark is there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Climbing = require(ReplicatedStorage.Shared.Character.Climbing)
local Ragdoll = require(ReplicatedStorage.Shared.Character.Ragdoll)
local Trove = require(ReplicatedStorage.Packages.Trove)

local OwnCharacter = {}

-- Starts watching. Returns a function that stops it.
function OwnCharacter.start(): () -> ()
	local trove = Trove.new()
	local player = Players.LocalPlayer

	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		-- (A character that is gone already has nothing left to watch.)
		if humanoid == nil or not humanoid:IsA("Humanoid") or character.Parent == nil then
			return
		end
		Climbing.switchOff(humanoid)

		local watching = Trove.new()
		trove:Add(watching)
		watching:Connect(character:GetAttributeChangedSignal(Ragdoll.RECOVERING_ATTRIBUTE), function()
			local recovering = character:GetAttribute(Ragdoll.RECOVERING_ATTRIBUTE) == true
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not recovering)
		end)
		-- The character is gone: stop watching it.
		watching:Connect(character.AncestryChanged, function()
			if not character:IsDescendantOf(game) then
				trove:Remove(watching)
			end
		end)
	end

	trove:Connect(player.CharacterAdded, watch)
	if player.Character ~= nil then
		task.spawn(watch, player.Character)
	end

	return function()
		trove:Destroy()
	end
end

return OwnCharacter
