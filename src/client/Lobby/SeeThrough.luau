--!strict

-- Keeps the lobby out of the player's way: a palm, a flag, a sign or a hopping dummy that comes between the camera and
-- the player's character turns nearly see-through for as long as it is there, on this screen only. (Nothing in the
-- artwork stops the camera, so it can pass behind and through it.)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LobbyLayout = require(ReplicatedStorage.Shared.Game.LobbyLayout)

local SeeThrough = {}

type Prop = {
	-- Its parts, and the box around them.
	parts: { BasePart },
	frame: CFrame,
	half: Vector3,
	-- A dummy moves: its box goes with this part of it.
	root: BasePart?,
	-- Its parts reach a screen one by one: something changed since they were last counted.
	changed: boolean,
	faded: number,
	listener: RBXScriptConnection,
}

-- How see-through something in the way gets (0 not at all, 1 gone; a dummy, with all its parts, more than the rest), and
-- how fast, per second.
local FADED = 0.82
local DUMMY_FADED = 0.95
local FADE_SPEED = 5
-- Things this close to the line from the camera to the character are in the way as well, in studs.
local MARGIN = 0.6
-- Half the size of the box around a dummy, in studs.
local DUMMY_HALF = Vector3.new(1.8, 2.7, 1)

-- Counts the parts of something again.
local function measure(instance: Instance, prop: Prop)
	prop.changed = false
	local parts: { BasePart } = {}
	if instance:IsA("BasePart") then
		prop.frame, prop.half = instance.CFrame, instance.Size / 2
		table.insert(parts, instance)
	end
	for _, part in instance:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	prop.parts = parts
	if instance:IsA("Model") then
		local root = instance:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") then
			prop.root, prop.half = root, DUMMY_HALF
		else
			local frame, size = instance:GetBoundingBox()
			prop.frame, prop.half = frame, size / 2
		end
	end
	for _, part in parts do
		part.LocalTransparencyModifier = prop.faded
	end
end

function SeeThrough.start()
	local props: { [Instance]: Prop } = {}
	local function add(instance: Instance)
		if props[instance] ~= nil then
			return
		end
		local prop: Prop
		prop = {
			parts = {},
			frame = CFrame.identity,
			half = Vector3.zero,
			root = nil,
			changed = true,
			faded = 0,
			listener = instance.DescendantAdded:Connect(function()
				prop.changed = true
			end),
		}
		props[instance] = prop
	end
	CollectionService:GetInstanceAddedSignal(LobbyLayout.SEE_THROUGH_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(LobbyLayout.SEE_THROUGH_TAG):Connect(function(instance: Instance)
		local prop = props[instance]
		if prop ~= nil then
			prop.listener:Disconnect()
			props[instance] = nil
		end
	end)
	for _, instance in CollectionService:GetTagged(LobbyLayout.SEE_THROUGH_TAG) do
		add(instance)
	end

	RunService.RenderStepped:Connect(function(seconds: number)
		local camera = Workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local head = if character ~= nil then character:FindFirstChild("Head") else nil
		if camera == nil or head == nil or not head:IsA("BasePart") then
			return
		end
		local eye, goal = camera.CFrame.Position, head.Position
		for instance, prop in props do
			if prop.changed then
				measure(instance, prop)
			end
			local frame = if prop.root ~= nil then prop.root.CFrame else prop.frame
			local blocks = LobbyLayout.crosses(frame, prop.half + Vector3.one * MARGIN, eye, goal)
			local target = if not blocks then 0 elseif prop.root ~= nil then DUMMY_FADED else FADED
			if prop.faded == target then
				continue
			end
			local step = FADE_SPEED * seconds
			prop.faded = if target > prop.faded
				then math.min(target, prop.faded + step)
				else math.max(target, prop.faded - step)
			for _, part in prop.parts do
				part.LocalTransparencyModifier = prop.faded
			end
		end
	end)
end

return SeeThrough
