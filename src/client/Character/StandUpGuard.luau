--!strict

-- Keeps the player's own character from falling over stiffly right after it stood up from a knock-down.
--
-- The server does the standing up and switches the "fall over" state off on its copy of the character. That switch is not
-- passed on to the player's computer, and once the server gives the character back it is this computer that decides how
-- the character reacts to landing. So the server marks the character while it is standing up and settling (see
-- `Ragdoll.RECOVERING_ATTRIBUTE`), and this keeps the state switched off here for as long as the mark is there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ragdoll = require(ReplicatedStorage.Shared.Character.Ragdoll)
local Trove = require(ReplicatedStorage.Packages.Trove)

local StandUpGuard = {}

-- Starts watching. Returns a function that stops it.
function StandUpGuard.start(): () -> ()
	local trove = Trove.new()
	local player = Players.LocalPlayer

	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid == nil or not humanoid:IsA("Humanoid") then
			return
		end

		local watching = Trove.new()
		trove:Add(watching)
		watching:Connect(character:GetAttributeChangedSignal(Ragdoll.RECOVERING_ATTRIBUTE), function()
			local recovering = character:GetAttribute(Ragdoll.RECOVERING_ATTRIBUTE) == true
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not recovering)
		end)
		-- The character is gone: stop watching it.
		watching:Connect(character.AncestryChanged, function()
			if character.Parent == nil then
				watching:Destroy()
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

return StandUpGuard
