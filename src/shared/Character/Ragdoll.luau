--!strict

-- Knocking a character down and getting it back up. (Taken from Bombastic; the getting up is new, see `standUp`.)
--
-- A knocked-down character goes properly limp: every joint except the one holding the root part to the
-- body is switched off and replaced by a loose ball-and-socket joint, so arms, legs and head flop around.
--
-- The server uses this (see Knockdowns), and also takes over the control of the character's movement while it is limp.
local Config = require(script.Parent.Parent.Config)
local Log = require(script.Parent.Parent.Log)

type Limp = {
	-- Steps that undo everything done to make the character limp, run when they stand up.
	undo: { () -> () },
	-- How many joints were loosened.
	jointCount: number,
	-- A humanoid normally dies when its neck joint is switched off, so that is allowed while limp.
	requiredNeck: boolean,
}

-- Characters that are currently limp. Weak, so a removed character is forgotten automatically.
local limp: { [Model]: Limp } = setmetatable({}, { __mode = "k" }) :: any

-- Characters that stood up a moment ago and are still settling (see `Ragdoll.standUp`), with the timer that ends it.
local settling: { [Model]: thread } = setmetatable({}, { __mode = "k" }) :: any

-- Characters that are standing up right now, each with a token that a new knock takes away to stop it.
local standing: { [Model]: {} } = setmetatable({}, { __mode = "k" }) :: any

local Ragdoll = {}

-- Set on a character from the moment it starts to stand up until it has settled. The player's own computer reads it,
-- and keeps its character from falling over stiffly for as long as it is set (see the client's OwnCharacter).
Ragdoll.RECOVERING_ATTRIBUTE = "RagdollRecovering"

local function partsOf(character: Model): { BasePart }
	local parts = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function throw(character: Model, impulse: Vector3)
	for _, part in partsOf(character) do
		part.AssemblyLinearVelocity = impulse
	end
end

-- A loose joint that already connects these two attachments, if the character came with one.
local function findExistingSocket(character: Model, a: Attachment, b: Attachment): BallSocketConstraint?
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BallSocketConstraint") then
			local first, second = descendant.Attachment0, descendant.Attachment1
			if (first == a and second == b) or (first == b and second == a) then
				return descendant
			end
		end
	end
	return nil
end

-- Loosens one joint: makes sure a loose ball-and-socket joint connects the same two attachments,
-- stops the joint from the rig from holding the parts in place, and remembers how to undo all of it.
local function loosen(
	character: Model,
	record: Limp,
	settings: Config.RagdollSettings,
	part0: BasePart,
	part1: BasePart,
	attachment0: Attachment,
	attachment1: Attachment,
	wasEnabled: boolean,
	setEnabled: (boolean) -> ()
)
	local socket = findExistingSocket(character, attachment0, attachment1)
	if socket ~= nil then
		-- Some rigs come with their loose joints, switched off. Switch it on, and back off again afterwards.
		local socketWasEnabled = socket.Enabled
		socket.Enabled = true
		table.insert(record.undo, function()
			socket.Enabled = socketWasEnabled
		end)
	else
		local created = Instance.new("BallSocketConstraint")
		created.Name = "LimpJoint"
		created.Attachment0 = attachment0
		created.Attachment1 = attachment1
		created.LimitsEnabled = true
		created.UpperAngle = settings.jointConeDegrees
		created.TwistLimitsEnabled = true
		created.TwistLowerAngle = -settings.jointTwistDegrees
		created.TwistUpperAngle = settings.jointTwistDegrees
		created.Parent = part0
		table.insert(record.undo, function()
			created:Destroy()
		end)
	end

	-- Joined parts must not collide with each other, or the limbs jitter.
	local noCollision = Instance.new("NoCollisionConstraint")
	noCollision.Name = "LimpNoCollision"
	noCollision.Part0 = part0
	noCollision.Part1 = part1
	noCollision.Parent = part0
	table.insert(record.undo, function()
		noCollision:Destroy()
	end)

	setEnabled(false)
	table.insert(record.undo, function()
		setEnabled(wasEnabled)
	end)

	record.jointCount += 1
end

-- Keeps the root part on the body when the character dies while it is limp (by landing in the water). Roblox switches the
-- root joint off then, and every screen has to wait for new positions of the body: it would hang still in the air for a
-- quarter of a second, just above the water. So this weld holds the same two parts, in the same way: as long as the root
-- joint is there it changes nothing. (It has to be there before they die. In the same moment is too late.)
local function holdRoot(record: Limp, humanoid: Humanoid, root: BasePart)
	local broke = humanoid.BreakJointsOnDeath
	humanoid.BreakJointsOnDeath = false
	table.insert(record.undo, function()
		humanoid.BreakJointsOnDeath = broke
	end)
	for _, other in root:GetConnectedParts() do
		if other ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "LimpRoot"
			weld.Part0 = root
			weld.Part1 = other
			weld.Parent = root
			table.insert(record.undo, function()
				weld:Destroy()
			end)
		end
	end
end

-- The states a limp humanoid must not slip into by itself.
local HELD_OFF_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Jumping,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Freefall,
	Enum.HumanoidStateType.Flying,
	Enum.HumanoidStateType.Landed,
	Enum.HumanoidStateType.Running,
	Enum.HumanoidStateType.RunningNoPhysics,
	Enum.HumanoidStateType.StrafingNoPhysics,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.PlatformStanding,
}

-- Switches every joint (except the one holding the root part) to a loose one. Characters are built
-- either from Motor6D joints (classic rigs) or AnimationConstraint joints (newer rigs), so both are handled.
local function makeLimp(character: Model, root: BasePart, settings: Config.RagdollSettings): Limp
	local record: Limp = { undo = {}, jointCount = 0, requiredNeck = true }

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		record.requiredNeck = humanoid.RequiresNeck
		humanoid.RequiresNeck = false
		table.insert(record.undo, function()
			humanoid.RequiresNeck = record.requiredNeck
		end)
		holdRoot(record, humanoid, root)

		-- Roblox moves a humanoid out of the limp state as soon as it lands (to running, for example).
		-- Switching those states off keeps it limp until it is told to stand up. The Dead state is left on: a limp
		-- character that runs out of health (by landing in the water) must still die.
		for _, state in HELD_OFF_STATES do
			local ok, wasEnabled = pcall(function(): boolean
				return humanoid:GetStateEnabled(state)
			end)
			if ok and wasEnabled then
				if pcall(humanoid.SetStateEnabled, humanoid, state, false) then
					table.insert(record.undo, function()
						humanoid:SetStateEnabled(state, true)
					end)
				end
			end
		end

		-- Animations (such as running) must not play on a limp body.
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator ~= nil then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0)
			end
			local connection = animator.AnimationPlayed:Connect(function(track)
				track:Stop(0)
			end)
			table.insert(record.undo, function()
				connection:Disconnect()
			end)
		end
	end

	-- A limp root part should not bump along the floor, which makes fast flights jitter.
	local rootCollided = root.CanCollide
	root.CanCollide = false
	table.insert(record.undo, function()
		root.CanCollide = rootCollided
	end)

	-- Collected first, because loosening adds new instances while we go through the character.
	local joints = character:GetDescendants()
	for _, joint in joints do
		if joint:IsA("Motor6D") then
			local part0, part1 = joint.Part0, joint.Part1
			-- The root joint keeps the root part attached to the body, so the character still has one centre.
			if part0 == nil or part1 == nil or part0 == root or part1 == root then
				continue
			end

			local attachment0 = Instance.new("Attachment")
			attachment0.Name = "LimpAttachment"
			attachment0.CFrame = joint.C0
			attachment0.Parent = part0
			table.insert(record.undo, function()
				attachment0:Destroy()
			end)

			local attachment1 = Instance.new("Attachment")
			attachment1.Name = "LimpAttachment"
			attachment1.CFrame = joint.C1
			attachment1.Parent = part1
			table.insert(record.undo, function()
				attachment1:Destroy()
			end)

			loosen(character, record, settings, part0, part1, attachment0, attachment1, joint.Enabled, function(enabled)
				joint.Enabled = enabled
			end)
		elseif joint:IsA("AnimationConstraint") then
			local attachment0, attachment1 = joint.Attachment0, joint.Attachment1
			local part0 = if attachment0 ~= nil then attachment0.Parent else nil
			local part1 = if attachment1 ~= nil then attachment1.Parent else nil
			if
				attachment0 == nil
				or attachment1 == nil
				or part0 == nil
				or part1 == nil
				or not part0:IsA("BasePart")
				or not part1:IsA("BasePart")
				or part0 == root
				or part1 == root
			then
				continue
			end

			loosen(character, record, settings, part0, part1, attachment0, attachment1, joint.Enabled, function(enabled)
				joint.Enabled = enabled
			end)
		end
	end

	return record
end

local function findParts(character: Model): (Humanoid?, BasePart?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and not root:IsA("BasePart") then
		root = nil
	end
	return humanoid, root :: BasePart?
end

-- Moves the character smoothly from one position to another: quick at first, then slowing down as it arrives.
-- Waits until it is there, or stops early (returning false) as soon as `going` says so.
local function glide(character: Model, from: CFrame, to: CFrame, seconds: number, going: () -> boolean): boolean
	local startedAt = os.clock()
	while character.Parent ~= nil do
		if not going() then
			return false
		end
		local progress = if seconds > 0 then math.min((os.clock() - startedAt) / seconds, 1) else 1
		character:PivotTo(from:Lerp(to, 1 - (1 - progress) ^ 2))
		if progress >= 1 then
			return true
		end
		task.wait()
	end
	return false
end

-- How high the middle of the root part sits above the floor when the character stands on it.
local function standingHeight(character: Model, humanoid: Humanoid, root: BasePart): number
	local legs = humanoid.HipHeight
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		-- A classic character has no hip height; its legs are what lift it.
		local leg = character:FindFirstChild("Left Leg")
		if leg ~= nil and leg:IsA("BasePart") then
			legs += leg.Size.Y
		end
	end
	return legs + root.Size.Y / 2
end

-- How far below this spot the solid floor is, or nil when there is none within `reach` (over the water).
local function floorGapBelow(character: Model, from: Vector3, reach: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(from, -Vector3.yAxis * reach, params)
	return if hit ~= nil then from.Y - hit.Position.Y else nil
end

-- Ends the settling of a character that stood up: it may fall over stiffly again.
local function endSettle(character: Model, humanoid: Humanoid)
	settling[character] = nil
	if humanoid.Parent ~= nil then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
	end
	if character.Parent ~= nil then
		character:SetAttribute(Ragdoll.RECOVERING_ATTRIBUTE, nil)
	end
end

-- Stops a stand-up that is under way: the character is let go where it is, still limp.
local function cancelStandUp(character: Model)
	if standing[character] == nil then
		return
	end
	standing[character] = nil
	for _, part in partsOf(character) do
		part.Anchored = false
	end
	character:SetAttribute(Ragdoll.RECOVERING_ATTRIBUTE, nil)
end

-- Gives every part of the character this velocity again, for a throw that has to be repeated (see Knockdowns).
function Ragdoll.push(character: Model, impulse: Vector3)
	throw(character, impulse)
end

-- Throws the character with the given velocity and leaves it limp, until `standUp` is called. A character that is
-- already limp, or in the middle of standing up, is simply thrown again. Returns whether the character could be knocked.
function Ragdoll.knock(character: Model, impulse: Vector3, settings: Config.RagdollSettings): boolean
	local humanoid, root = findParts(character)
	if humanoid == nil or root == nil then
		return false
	end

	cancelStandUp(character)

	-- Knocked down again while still settling from the last time: that ends the settling first, so the states it held
	-- off are remembered as they really were.
	local waiting = settling[character]
	if waiting ~= nil then
		task.cancel(waiting)
		endSettle(character, humanoid)
	end

	if limp[character] == nil then
		limp[character] = makeLimp(character, root, settings)
		Log.debug("Ragdoll", `{character.Name} went limp ({limp[character].jointCount} joints loosened)`)
	end

	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)

	-- Every loose part gets the same push, so the whole character is thrown as one.
	throw(character, impulse)

	return true
end

-- Whether the character is currently limp (thrown, lying, or standing up).
function Ragdoll.isLimp(character: Model): boolean
	return limp[character] ~= nil
end

-- Whether there is floor under the character, close enough that it has come down (it is not flying over the water).
function Ragdoll.isOverFloor(character: Model, settings: Config.RagdollSettings): boolean
	local humanoid, root = findParts(character)
	if humanoid == nil or root == nil then
		return false
	end
	local reach = standingHeight(character, humanoid, root) + settings.landedReach
	return floorGapBelow(character, root.Position, reach) ~= nil
end

-- Stands a limp character back up, quickly: it glides upright onto the floor under it in `standUpSeconds` (so it can
-- never end up stuck inside the floor), then its joints are put back and it is let go. Waits until it is done.
-- A new knock while it is standing up stops this at once; the character stays limp and is thrown again. Returns
-- whether it stood up. A character that is not limp is left alone (and counts as standing).
function Ragdoll.standUp(character: Model, settings: Config.RagdollSettings): boolean
	local humanoid, root = findParts(character)
	local record = limp[character]
	if humanoid == nil or root == nil or record == nil then
		return record == nil
	end
	if humanoid.Health <= 0 then
		return false
	end

	local token = {}
	standing[character] = token
	local function going(): boolean
		return standing[character] == token and humanoid.Health > 0
	end

	-- The player's own computer is told straight away that the character is standing up.
	character:SetAttribute(Ragdoll.RECOVERING_ATTRIBUTE, true)
	local parts = partsOf(character)
	for _, part in parts do
		part.Anchored = true
	end

	-- Upright, facing the way the character was turned (for a character lying flat on its front or back, the way its
	-- head points), with its feet on the floor below.
	local startPivot = character:GetPivot()
	local facing = Vector3.new(startPivot.LookVector.X, 0, startPivot.LookVector.Z)
	if facing.Magnitude < 1e-3 then
		facing = Vector3.new(startPivot.UpVector.X, 0, startPivot.UpVector.Z)
	end
	if facing.Magnitude < 1e-3 then
		facing = -Vector3.zAxis
	end
	local height = standingHeight(character, humanoid, root)
	local target = startPivot.Position
	local gap = floorGapBelow(character, root.Position + Vector3.yAxis * height, height + settings.standUpFloorReach)
	if gap ~= nil then
		local floorY = root.Position.Y + height - gap
		target = Vector3.new(target.X, floorY + height + settings.floorGap, target.Z)
	end
	if
		not glide(character, startPivot, CFrame.lookAt(target, target + facing.Unit), settings.standUpSeconds, going)
	then
		return false
	end

	standing[character] = nil
	for _, undo in record.undo do
		undo()
	end
	limp[character] = nil
	for _, part in parts do
		part.Anchored = false
		-- It stands where it was put: whatever speed the throw left on it is gone.
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end

	humanoid.AutoRotate = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)

	-- Just after standing up, control goes back to the player's computer and the character lands. A character that
	-- just had its joints put back must not tip over stiffly in that moment, so that is held off for a short while.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	settling[character] = task.delay(settings.settleSeconds, endSettle, character, humanoid)
	Log.debug("Ragdoll", `{character.Name} stood up`)
	return true
end

return Ragdoll
