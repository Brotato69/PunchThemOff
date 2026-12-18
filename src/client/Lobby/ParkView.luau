--!strict

-- Moves this screen's copy of Punch Park's targets by the server's clock (ParkRules.targetOffset), so they glide
-- smoothly and stand exactly where the server checks punches. A punched target tips over and pops back up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)

local ParkView = {}

function ParkView.start()
	local center = ParkRules.center(Config.lobby)
	local targets: { [Instance]: Config.ParkTarget } = {}

	local function track(child: Instance)
		local index = child:GetAttribute(ParkRules.TARGET_ATTRIBUTE)
		local target = if typeof(index) == "number" then Config.park.targets[index] else nil
		if child:IsA("Model") and target ~= nil then
			targets[child] = target
		end
	end

	task.spawn(function()
		local park = Workspace:WaitForChild(ParkRules.MODEL_NAME)
		park.ChildAdded:Connect(track)
		park.ChildRemoved:Connect(function(child: Instance)
			targets[child] = nil
		end)
		for _, child in park:GetChildren() do
			track(child)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for instance, target in targets do
			local model = instance :: Model
			local downUntil = model:GetAttribute(ParkRules.DOWN_ATTRIBUTE)
			local tilt = ParkRules.tilt(if typeof(downUntil) == "number" then downUntil else nil, now, Config.park)
			-- Tips away from the side players come from.
			model:PivotTo(CFrame.new(center + ParkRules.targetOffset(target, now)) * CFrame.Angles(0, 0, -tilt))
		end
	end)
end

return ParkView
