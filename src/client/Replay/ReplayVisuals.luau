--!strict

-- What the knockout replay shows of the match: copies of the two players and of the platform, that only look like them.
-- They have no scripts, sounds or physics, nothing in the game takes them for the real ones, and they are only ever in
-- the replay's own picture, never in the world.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local ReplayVisuals = {}

-- A copy of a body: the parts of it that move, and which part of the recording (its number) each of them follows.
export type Copy = {
	model: Model,
	moving: { BasePart },
	follows: { number },
}

-- What a body looks like is made of these. Everything else in it is left out of the copy.
local LOOKS = {
	"Model",
	"Folder",
	"BasePart",
	"Accessory",
	"Attachment",
	"Decal",
	"DataModelMesh",
	"SurfaceAppearance",
	"WrapLayer",
	"WrapTarget",
	"Clothing",
	"ShirtGraphic",
	"BodyColors",
	"CharacterMesh",
	"Humanoid",
	"FaceControls",
	-- (Clothes look at how the parts of a body hang together: without that a hoodie does not fit, and does not bend along.
	-- Every part of a copy is anchored, so these hold nothing and move nothing.)
	"JointInstance",
	"AnimationConstraint",
	"BallSocketConstraint",
	"RigidConstraint",
}

local function isLook(item: Instance): boolean
	for _, class in LOOKS do
		if item:IsA(class) then
			return true
		end
	end
	return false
end

local function key(item: Instance): string
	return `{item.ClassName}/{item.Name}`
end

-- Finds the copy of every part of `source`, by the way there from its body: its name, and for things with the same name
-- (two hats) their order. A copy leaves out what may not be copied.
local function match(source: Instance, copy: Instance, found: { [BasePart]: BasePart })
	if source:IsA("BasePart") and copy:IsA("BasePart") then
		found[source] = copy
	end
	local named: { [string]: { Instance } } = {}
	for _, child in copy:GetChildren() do
		local name = key(child)
		local same = named[name] or {}
		named[name] = same
		table.insert(same, child)
	end
	local seen: { [string]: number } = {}
	for _, child in source:GetChildren() do
		if child.Archivable then
			local name = key(child)
			local count = (seen[name] or 0) + 1
			seen[name] = count
			local same = named[name]
			local twin: Instance? = if same ~= nil then same[count] else nil
			if twin ~= nil then
				match(child, twin, found)
			end
		end
	end
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.LocalTransparencyModifier = 0
end

-- Copies a body, whose recording has these parts (`solid`: the numbers of its own arms, legs and so on). Nil when it
-- cannot be copied, or is not the body it was: one of those is gone. What it got later (clothes that were late) was not
-- recorded, so it is left out: it would hang in the air on its own.
function ReplayVisuals.body(body: Model, parts: { BasePart }, solid: { number }): Copy?
	-- (Roblox's characters are not to be copied unless this says so.)
	local was = body.Archivable
	body.Archivable = true
	local model = body:Clone() :: Model?
	body.Archivable = was
	if model == nil then
		return nil
	end
	local found: { [BasePart]: BasePart } = {}
	match(body, model, found)
	for _, item in model:GetDescendants() do
		if not isLook(item) then
			item:Destroy()
		elseif item:IsA("Humanoid") then
			-- (It is only there because clothes need one.)
			item.EvaluateStateMachine = false
			item.RequiresNeck = false
			item.BreakJointsOnDeath = false
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		elseif item:IsA("BasePart") then
			still(item)
		elseif item:IsA("JointInstance") or item:IsA("Constraint") then
			-- (Some of them are off while a body is limp. Both kinds are switched on in the same way.)
			(item :: Constraint).Enabled = true
		end
	end
	for _, item in { model :: Instance, unpack(model:GetDescendants()) } do
		for _, tag in CollectionService:GetTags(item) do
			CollectionService:RemoveTag(item, tag)
		end
	end
	local moving: { BasePart } = {}
	local follows: { number } = {}
	for index, part in parts do
		local copy: BasePart? = found[part]
		if copy ~= nil and copy:IsDescendantOf(model) then
			table.insert(moving, copy)
			table.insert(follows, index)
		elseif table.find(solid, index) ~= nil then
			model:Destroy()
			return nil
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and table.find(moving, item) == nil then
			item:Destroy()
		end
	end
	return { model = model, moving = moving, follows = follows }
end

-- Puts a copy where its body is, part by part (in the order of the recording).
function ReplayVisuals.pose(copy: Copy, body: { CFrame })
	local places: { CFrame } = table.create(#copy.moving)
	for index, part in copy.follows do
		places[index] = body[part]
	end
	Workspace:BulkMoveTo(copy.moving, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Copies one part of the platform, as it was.
function ReplayVisuals.piece(part: BasePart, cframe: CFrame, color: Color3, transparency: number): BasePart
	local copy = part:Clone()
	copy:ClearAllChildren()
	still(copy)
	copy.CanQuery = true
	copy.CFrame = cframe
	copy.Color = color
	copy.Transparency = transparency
	return copy
end

return ReplayVisuals
