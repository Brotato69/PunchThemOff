--!strict

-- Builds a dummy: a plain blocky avatar with no player behind it, which can be punched and thrown like a player. The
-- training dummies and the hopping dummies in the lobby and the test fighters in Studio are all made here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Climbing = require(ReplicatedStorage.Shared.Character.Climbing)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)

local Dummy = {}

export type Look = {
	-- The name over its head.
	displayName: string,
	skin: Color3,
	shirt: Color3,
	pants: Color3,
}

export type Options = {
	look: Look,
	-- Its name in the world.
	name: string,
	-- The id its damage is kept under (see Damages.bodyId).
	bodyId: string,
	-- Where its body (HumanoidRootPart) goes, given its hip height and the height of its body part.
	place: (hipHeight: number, rootHeight: number) -> CFrame,
}

-- Keeps the movement of a dummy with the server. Without a player behind it, Roblox hands it to the computer of a player
-- who is near, also again as soon as anything is put on it: so this is needed once more after that.
function Dummy.keepWithServer(dummy: Model)
	for _, part in dummy:GetDescendants() do
		if part:IsA("BasePart") then
			part:SetNetworkOwner(nil)
		end
	end
end

-- Builds one dummy and puts it in the world, ready to be punched. It never walks by itself. Yields while Roblox builds
-- it.
function Dummy.build(options: Options): Model
	local look = options.look
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = look.skin
	description.LeftArmColor = look.skin
	description.RightArmColor = look.skin
	description.TorsoColor = look.shirt
	description.LeftLegColor = look.pants
	description.RightLegColor = look.pants
	local dummy = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	dummy.Name = options.name
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	assert(humanoid ~= nil and root ~= nil and root:IsA("BasePart"), "the dummy has a body")
	humanoid.DisplayName = look.displayName
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	Climbing.switchOff(humanoid)
	dummy:PivotTo(options.place(AvatarGeometry.hipHeight(humanoid), root.Size.Y))
	dummy:SetAttribute(Damages.BODY_ID_ATTRIBUTE, options.bodyId)
	CollectionService:AddTag(dummy, Damages.PUNCHABLE_TAG)
	dummy.Parent = workspace
	Dummy.keepWithServer(dummy)
	return dummy
end

-- Whether a dummy is gone, dead, or touching the water.
function Dummy.isOut(dummy: Model, waterTop: number): boolean
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if dummy.Parent == nil or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return true
	end
	local hipHeight = AvatarGeometry.hipHeight(humanoid)
	return WaterRules.touches(WaterRules.feetHeight(root.Position.Y, root.Size.Y, hipHeight), waterTop)
end

return Dummy
