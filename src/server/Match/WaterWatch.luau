--!strict

-- Watches every player's character and puts them out the moment their feet touch the water. The server decides this
-- on its own, from where it sees the character, so a player's computer cannot claim to still be standing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)

local WaterWatch = {}

-- `onSplash` is told who touched the water, where, and exactly when (os.clock()), so the match can order players who
-- fall in at nearly the same moment. A character is reported once; it is taken out of the game (its Humanoid dies).
-- Returns a function that stops watching.
function WaterWatch.start(waterTop: number, onSplash: (player: Player, position: Vector3, at: number) -> ()): () -> ()
	-- Characters already reported. Weak, so a removed character is forgotten by itself.
	local splashed: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

	local connection = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character == nil or splashed[character] then
				continue
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart")
			if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
				continue
			end
			local feet = WaterRules.feetHeight(root.Position.Y, root.Size.Y, humanoid.HipHeight)
			if WaterRules.touches(feet, waterTop) then
				splashed[character] = true
				humanoid.Health = 0
				onSplash(player, root.Position, now)
			end
		end
	end)

	return function()
		connection:Disconnect()
	end
end

return WaterWatch
