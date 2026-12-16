--!strict

-- A practice dummy to punch while testing alone in Studio. It stands in the middle of the arena, takes damage and is
-- knocked down like a player, and comes back in the middle a moment after it lands in the water. It is a stand-in
-- until the tutorial dummy in the lobby (stage 4), and only exists in Studio.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local Safely = require(ReplicatedStorage.Shared.Safely)
local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)

local PracticeDummy = {}

-- The id the dummy's damage is kept under.
PracticeDummy.bodyId = "Dummy"

-- How often the dummy is checked, and how long it stays gone after landing in the water, in seconds.
local CHECK_SECONDS = 0.25
local COMEBACK_SECONDS = 2

export type Options = {
	-- Where it stands (its feet on `floor`, a height), and the point it faces.
	position: Vector3,
	facing: Vector3,
	floor: number,
	-- The surface of the water: touching it sends the dummy back to the middle.
	waterTop: number,
	-- The tag that makes it punchable.
	tag: string,
	-- Told every time a new dummy stands there (to set its damage back to 0%).
	onSpawned: (dummy: Model) -> (),
}

-- Builds one dummy (a plain blocky avatar). It has no player, so the server moves it. Yields while Roblox builds it.
local function build(options: Options): Model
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
	-- It never walks by itself.
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	local height = options.floor + humanoid.HipHeight + root.Size.Y / 2
	local at = Vector3.new(options.position.X, height, options.position.Z)
	dummy:PivotTo(CFrame.lookAt(at, Vector3.new(options.facing.X, height, options.facing.Z)))
	dummy:SetAttribute(Damages.BODY_ID_ATTRIBUTE, PracticeDummy.bodyId)
	CollectionService:AddTag(dummy, options.tag)
	dummy.Parent = workspace
	-- Without a player behind it, Roblox would hand its movement to a nearby player's computer. The server keeps it.
	for _, part in dummy:GetDescendants() do
		if part:IsA("BasePart") then
			part:SetNetworkOwner(nil)
		end
	end
	return dummy
end

-- Whether the dummy is gone, dead, or touching the water.
local function isOut(dummy: Model, waterTop: number): boolean
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if dummy.Parent == nil or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return true
	end
	return WaterRules.touches(WaterRules.feetHeight(root.Position.Y, root.Size.Y, humanoid.HipHeight), waterTop)
end

-- Puts a dummy in place and keeps one there for as long as the server runs.
function PracticeDummy.start(options: Options)
	task.spawn(function()
		local dummy = build(options)
		options.onSpawned(dummy)
		while true do
			task.wait(CHECK_SECONDS)
			Safely.run("PracticeDummy", function()
				if isOut(dummy, options.waterTop) then
					dummy:Destroy()
					task.wait(COMEBACK_SECONDS)
					dummy = build(options)
					options.onSpawned(dummy)
				end
			end)
		end
	end)
end

return PracticeDummy
