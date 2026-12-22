--!strict

-- The hop back from a glove clash, carried out by the server: each player in a clash hops straight back from where the
-- gloves met, a little way along the ground and a little up, keeps facing the clash, and lands on their feet (the path
-- is in ClashRules). For the moment it lasts the server moves them itself, as it does a body that was hit, so the hop is
-- the same on every screen, a cheater's computer cannot skip it, and the referee does not take it for cheating. It does
-- not stop at the platform's edge: hopping off it means falling in the water. A hopping player can still be hit, which
-- ends the hop (Knockdowns stops it before throwing them).
--
-- While a character hops it has ClashRules.HOP_ATTRIBUTE, so every screen raises its arms (see the client's ClashPose).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ClashRules = require(ReplicatedStorage.Shared.Game.ClashRules)
local Config = require(ReplicatedStorage.Shared.Config)
local CharacterControl = require(script.Parent.CharacterControl)

local ClashHops = {}

-- A hop is given up when something else moved the character this far from where the hop put it (it was sent back to the
-- lobby, say), in studs.
local MOVED_AWAY_STUDS = 6
-- A hop that ends with floor this close below the character's feet lands on it, in studs. Otherwise the player hopped
-- off the platform (or onto a hole) and falls on.
local FLOOR_REACH_STUDS = 1.5

export type Options = {
	control: CharacterControl.Control,
	-- Nil: Config.glove.
	glove: Config.GloveSettings?,
	-- The clock (os.clock()), replaceable in tests.
	now: (() -> number)?,
}

export type ClashHops = {
	-- Starts a hop for this body, straight back from `middle` (where the gloves met). Returns whether it started: not for
	-- a body that is dead or has no root part.
	hop: (body: Model, middle: Vector3) -> boolean,
	isHopping: (body: Model) -> boolean,
	-- Ends this body's hop at once, where it is (it was hit). Does nothing if it is not hopping.
	stop: (body: Model) -> (),
	-- Moves every hop on to `now`, and lands those that are over. The real game calls this before every physics step.
	step: (now: number) -> (),
}

type Hop = {
	startedAt: number,
	start: Vector3,
	away: Vector3,
	humanoid: Humanoid,
	root: BasePart,
	-- Where the hop last put the character's middle, and whether that was the end of the hop.
	target: Vector3,
	arrived: boolean,
	-- Holds the constraints that move and turn the character; removing it ends both.
	attachment: Attachment,
	mover: AlignPosition,
}

-- How far the feet of a body are below the middle of its root part. R6 bodies have no hip height: their legs are 2
-- studs long.
local function legHeight(humanoid: Humanoid, root: BasePart): number
	local hip = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	return root.Size.Y / 2 + hip
end

-- Whether there is floor right under the body's feet.
local function onFloor(body: Model, humanoid: Humanoid, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { body }
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local reach = legHeight(humanoid, root) + FLOOR_REACH_STUDS
	return Workspace:Raycast(root.Position, -Vector3.yAxis * reach, params) ~= nil
end

function ClashHops.new(options: Options): ClashHops
	local control = options.control
	local glove = options.glove or Config.glove
	local clock = options.now or os.clock
	-- The hops under way. Not weak: a hop must always be finished (its constraints removed, the body given back), and
	-- each one is within a moment, or at the next step once its body is gone.
	local hops: { [Model]: Hop } = {}

	-- Ends a hop. `landed`: it ran its whole way, so the body lands; otherwise it is left where it is (it was hit, or
	-- moved elsewhere).
	local function finish(body: Model, hop: Hop, landed: boolean)
		hops[body] = nil
		hop.attachment:Destroy()
		if body.Parent ~= nil then
			body:SetAttribute(ClashRules.HOP_ATTRIBUTE, nil)
			if landed and hop.root.Parent ~= nil then
				-- On the floor it stands still; over the water it falls on in the arc of the hop.
				hop.root.AssemblyAngularVelocity = Vector3.zero
				hop.root.AssemblyLinearVelocity = if onFloor(body, hop.humanoid, hop.root)
					then Vector3.zero
					else ClashRules.hopEndVelocity(hop.away, glove)
			end
		end
		control.release(body, "Clash")
	end

	return {
		hop = function(body: Model, middle: Vector3): boolean
			local humanoid = body:FindFirstChildOfClass("Humanoid")
			local root = body:FindFirstChild("HumanoidRootPart")
			if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
				return false
			end
			local running = hops[body]
			if running ~= nil then
				finish(body, running, false)
			end
			local start = root.Position
			local away = ClashRules.awayFrom(start, middle, root.CFrame.LookVector)

			control.hold(body, "Clash")
			local attachment = Instance.new("Attachment")
			attachment.Name = "ClashHop"
			local mover = Instance.new("AlignPosition")
			mover.Name = "ClashHopMover"
			mover.Mode = Enum.PositionAlignmentMode.OneAttachment
			mover.RigidityEnabled = true
			mover.Attachment0 = attachment
			mover.Position = start
			mover.Parent = attachment
			-- It keeps facing the clash all the way.
			local turner = Instance.new("AlignOrientation")
			turner.Name = "ClashHopTurner"
			turner.Mode = Enum.OrientationAlignmentMode.OneAttachment
			turner.RigidityEnabled = true
			turner.Attachment0 = attachment
			turner.CFrame = CFrame.lookAt(Vector3.zero, -away)
			turner.Parent = attachment
			attachment.Parent = root

			body:SetAttribute(ClashRules.HOP_ATTRIBUTE, true)
			hops[body] = {
				startedAt = clock(),
				start = start,
				away = away,
				humanoid = humanoid,
				root = root,
				target = start,
				arrived = false,
				attachment = attachment,
				mover = mover,
			}
			return true
		end,
		isHopping = function(body: Model): boolean
			return hops[body] ~= nil
		end,
		stop = function(body: Model)
			local hop = hops[body]
			if hop ~= nil then
				finish(body, hop, false)
			end
		end,
		step = function(now: number)
			for body, hop in hops do
				-- Gone, out, or moved elsewhere by something else (back to the lobby, say): the hop is over.
				local gone = body.Parent == nil or hop.root.Parent == nil or hop.humanoid.Health <= 0
				if gone or (hop.root.Position - hop.target).Magnitude > MOVED_AWAY_STUDS then
					finish(body, hop, false)
				elseif hop.arrived then
					finish(body, hop, true)
				elseif now - hop.startedAt >= glove.clashHopSeconds then
					-- One last step to the very end of the hop, on the ground again; it lands at the next.
					hop.arrived = true
					hop.target = ClashRules.hopPosition(hop.start, hop.away, glove.clashHopSeconds, glove)
					hop.mover.Position = hop.target
				else
					hop.target = ClashRules.hopPosition(hop.start, hop.away, now - hop.startedAt, glove)
					hop.mover.Position = hop.target
				end
			end
		end,
	}
end

-- Starts moving hops in the real game: before every physics step, so each step moves the characters along their hop.
function ClashHops.start(options: Options): ClashHops
	local hops = ClashHops.new(options)
	local clock = options.now or os.clock
	RunService.PreSimulation:Connect(function()
		hops.step(clock())
	end)
	return hops
end

return ClashHops
