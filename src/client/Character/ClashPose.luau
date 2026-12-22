--!strict

-- The arms-up pose of a body hopping back from a glove clash: a surprised "whoa!". While a body has
-- ClashRules.HOP_ATTRIBUTE (the server sets it for the hop), both arms swing up above the head and a little back, and
-- when it lands they come down again. Made in code on every screen, for every player and test fighter; a hand-made
-- animation can take its place later.
--
-- It turns the shoulder joints through their Transform, after Roblox's animation has set it and before the physics step,
-- as Roblox asks now that R15 bodies have AnimationConstraint joints (older Motor6D bodies work the same way). It blends
-- from what the animation shows to the pose and back (see ClashRules.blendArm), so the arms never snap.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClashRules = require(ReplicatedStorage.Shared.Game.ClashRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)

local ClashPose = {}

-- The shoulder joints, by name: an R15 body's, then an R6 body's.
local SHOULDERS: { { name: string, side: ClashRules.Side } } = {
	{ name = "RightShoulder", side = "Right" },
	{ name = "LeftShoulder", side = "Left" },
	{ name = "Right Shoulder", side = "Right" },
	{ name = "Left Shoulder", side = "Left" },
}

type Joint = AnimationConstraint | Motor6D

type Arm = {
	joint: Joint,
	side: ClashRules.Side,
	-- Where the joint sits on the upper body (see ClashRules.armsUpTransform).
	frame: CFrame,
	-- What the animation shows, and what this wrote last. While the joint still shows what this wrote, nothing else has
	-- set it since (a body with no animation playing), and the arm blends from `animated` again.
	animated: CFrame,
	written: CFrame?,
}

type Pose = {
	weight: number,
	arms: { Arm },
	animator: Animator?,
}

-- A shoulder joint of the body by this name: an AnimationConstraint if there is one, else a Motor6D.
local function findJoint(body: Model, name: string): Joint?
	local motor: Motor6D? = nil
	for _, descendant in body:GetDescendants() do
		if descendant.Name ~= name then
			continue
		end
		if descendant:IsA("AnimationConstraint") then
			return descendant
		elseif descendant:IsA("Motor6D") and motor == nil then
			motor = descendant
		end
	end
	return motor
end

local function setTransform(joint: Joint, transform: CFrame)
	if joint:IsA("Motor6D") then
		joint.Transform = transform
	else
		(joint :: AnimationConstraint).Transform = transform
	end
end

local function frameOf(joint: Joint): CFrame?
	if joint:IsA("Motor6D") then
		return joint.C0
	end
	local attachment = (joint :: AnimationConstraint).Attachment0
	return if attachment ~= nil then attachment.CFrame else nil
end

local function newPose(body: Model): Pose?
	local arms: { Arm } = {}
	for _, shoulder in SHOULDERS do
		local joint = findJoint(body, shoulder.name)
		local frame = if joint ~= nil then frameOf(joint) else nil
		if joint ~= nil and frame ~= nil then
			table.insert(arms, {
				joint = joint,
				side = shoulder.side,
				frame = frame,
				animated = joint.Transform,
				written = nil,
			})
		end
	end
	if #arms == 0 then
		return nil
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass("Animator") else nil
	return { weight = 0, arms = arms, animator = animator }
end

local function show(pose: Pose)
	for _, arm in pose.arms do
		if arm.joint.Parent == nil then
			continue
		end
		local now = arm.joint.Transform
		local written = arm.written
		if written == nil or not now:FuzzyEq(written, 1e-4) then
			arm.animated = now
		end
		local blended = ClashRules.blendArm(arm.animated, arm.frame, arm.side, pose.weight, Config.effects)
		setTransform(arm.joint, blended)
		arm.written = blended
	end
end

function ClashPose.start()
	-- The bodies that show some of the pose right now. One that is removed from the game is forgotten.
	local poses: { [Model]: Pose } = {}

	-- A body that has just started hopping starts to show the pose.
	local function consider(body: Instance?)
		if body == nil or not body:IsA("Model") or poses[body] ~= nil then
			return
		end
		if body:GetAttribute(ClashRules.HOP_ATTRIBUTE) == true then
			local pose = newPose(body)
			if pose ~= nil then
				poses[body] = pose
			end
		end
	end

	-- After the animation has set the joints, before the physics step moves the parts.
	RunService.PreSimulation:Connect(function(step: number)
		-- Every body that can clash: players' characters and test fighters.
		for _, player in Players:GetPlayers() do
			consider(player.Character)
		end
		for _, tagged in CollectionService:GetTagged(Damages.PUNCHABLE_TAG) do
			consider(tagged)
		end
		for body, pose in poses do
			if body.Parent == nil then
				poses[body] = nil
				continue
			end
			local hopping = body:GetAttribute(ClashRules.HOP_ATTRIBUTE) == true
			pose.weight = ClashRules.poseWeight(pose.weight, step, hopping, Config.effects)
			-- A far-away body whose animation is only worked out now and then is left as it is, as Roblox asks.
			local animator = pose.animator
			if animator == nil or not animator.EvaluationThrottled then
				show(pose)
			end
			if pose.weight <= 0 then
				poses[body] = nil
			end
		end
	end)
end

return ClashPose
