--!strict

-- A practice dummy to punch while testing alone in Studio. It stands in the middle of the arena, facing the first start
-- spot. It is a stand-in until the tutorial dummy in the lobby (stage 4), and only exists in Studio.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local PracticeDummy = {}

-- Builds the dummy (a plain blocky avatar) standing on `floor` (a height) at `position`, facing `facing`, tagged `tag`
-- so the punch code can hit it. It cannot move by itself. Yields while Roblox builds the avatar.
function PracticeDummy.spawn(position: Vector3, facing: Vector3, floor: number, tag: string): Model
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = Color3.fromRGB(255, 204, 128)
	description.TorsoColor = Color3.fromRGB(255, 140, 64)
	description.LeftArmColor = Color3.fromRGB(255, 204, 128)
	description.RightArmColor = Color3.fromRGB(255, 204, 128)
	description.LeftLegColor = Color3.fromRGB(90, 140, 220)
	description.RightLegColor = Color3.fromRGB(90, 140, 220)
	local dummy = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	dummy.Name = "PracticeDummy"
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	assert(humanoid ~= nil and root ~= nil and root:IsA("BasePart"), "the dummy has a body")
	humanoid.DisplayName = "Practice Dummy"
	root.Anchored = true
	local height = floor + humanoid.HipHeight + root.Size.Y / 2
	dummy:PivotTo(CFrame.lookAt(Vector3.new(position.X, height, position.Z), Vector3.new(facing.X, height, facing.Z)))
	CollectionService:AddTag(dummy, tag)
	dummy.Parent = workspace
	return dummy
end

return PracticeDummy
