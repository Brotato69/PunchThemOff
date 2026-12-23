--!strict

-- The measurements of an avatar that the game uses, the same on the server and on every screen: how high its feet are
-- below its middle (for standing it on a spot and for the water), and where it holds its glove.
--
-- Avatars keep the size and shape their players chose (the owner's decision of 23 Dec 2026), so the glove is held from
-- the real chest: as far in front of it, and at the same share of its height, as a standard avatar holds it. Only a very
-- tall avatar holds it lower than that, so its punches still reach the smallest. The glove itself and how far it shoots
-- out are the same for everyone.
local Config = require(script.Parent.Parent.Config)

local AvatarGeometry = {}

-- How far the feet are below the bottom of the HumanoidRootPart. R6 bodies have no hip height: their legs are 2 studs
-- long.
function AvatarGeometry.hipHeight(humanoid: Humanoid): number
	return if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
end

-- How far the feet are below the middle of the HumanoidRootPart.
function AvatarGeometry.legHeight(root: BasePart, humanoid: Humanoid): number
	return root.Size.Y / 2 + AvatarGeometry.hipHeight(humanoid)
end

-- The chest of a body: the part the glove is held in front of. Nil for a body that has none.
function AvatarGeometry.chest(character: Model, humanoid: Humanoid): BasePart?
	local name = if humanoid.RigType == Enum.HumanoidRigType.R6 then "Torso" else "UpperTorso"
	local part = character:FindFirstChild(name)
	return if part ~= nil and part:IsA("BasePart") then part else nil
end

-- The middle the glove of a body facing `direction` (flat) is held from: PunchRules.heldPosition puts the glove
-- `heldDistance` in front of it and `heldHeight` above it. For a standard avatar this is about the middle of its body,
-- as it always was; any other avatar holds its glove the same distance in front of its own chest, at the same share of
-- its chest's height, but never higher above the floor than `heldMostHeight`. Nil for a body with no chest.
function AvatarGeometry.punchOrigin(
	character: Model,
	humanoid: Humanoid,
	direction: Vector3,
	glove: Config.GloveSettings?
): Vector3?
	local settings = glove or Config.glove
	local chest = AvatarGeometry.chest(character, humanoid)
	if chest == nil then
		return nil
	end
	local half = chest.Size / 2
	local frame = chest.CFrame
	-- How far the chest reaches out in front of its middle, along the punch (it may lean or turn a little).
	local front = math.abs(direction:Dot(frame.RightVector)) * half.X
		+ math.abs(direction:Dot(frame.UpVector)) * half.Y
		+ math.abs(direction:Dot(frame.LookVector)) * half.Z
	local height = chest.Position.Y + chest.Size.Y * settings.heldChestShare
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		local feet = root.Position.Y - AvatarGeometry.legHeight(root, humanoid)
		height = math.min(height, feet + settings.heldMostHeight)
	end
	local middle = chest.Position + direction * (front - settings.standardChestDepth / 2)
	return Vector3.new(middle.X, height - settings.heldHeight, middle.Z)
end

return AvatarGeometry
