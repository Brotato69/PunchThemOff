--!strict

-- Watches the fighters in a running fight and puts right what a cheat did. Referee holds the rules; this gathers where
-- everyone is and carries out its verdicts: a fighter who moved while their glove was out, or faster than walking
-- allows, is put back where they were, and one hanging in the air is taken over by the server, so they drop.
--
-- Only real players are watched: test fighters and the training dummy are moved by the server anyway. Every
-- correction is written to the Output window and counted in the analytics, so it shows if it ever happens to honest
-- players.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Safely = require(ReplicatedStorage.Shared.Safely)
local CharacterControl = require(script.Parent.CharacterControl)
local Referee = require(script.Parent.Referee)

export type Options = {
	control: CharacterControl.Control,
	-- Whether this player is a fighter still in a running fight: nobody else is judged.
	isJudged: (userId: number) -> boolean,
	-- Until when this player's latest punch keeps them in place (PunchService.lockedUntil).
	lockedUntil: (userId: number) -> number?,
	-- How fast fighters walk, in studs per second.
	walkSpeed: number,
	-- Told every time a player is put right, with the reason (for the analytics).
	onPutRight: ((player: Player, reason: Referee.Reason) -> ())?,
	-- The limits (Config.referee unless a test gives its own).
	settings: Config.RefereeSettings?,
}

export type RefereeService = {
	-- This player's punch just started: where they stand now is where they stay while the glove is out.
	punched: (player: Player) -> (),
	-- Whether this player may start a punch now: not just after being put back, nor while dropped from the air.
	mayPunch: (userId: number) -> boolean,
	stop: () -> (),
}

type Body = {
	player: Player,
	character: Model,
	root: BasePart,
}

-- How wide the search for ground under a character's feet is: about the width of their feet, so a player on the very
-- edge of a tile, with their middle already over the gap, still stands on it.
local FOOT_RADIUS = 1

local RefereeService = {}

-- How far a character's feet are below the middle of its HumanoidRootPart.
local function legHeight(root: BasePart, humanoid: Humanoid): number
	-- R6 bodies have no hip height: their legs are 2 studs long.
	local hip = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	return root.Size.Y / 2 + hip
end

function RefereeService.start(options: Options): RefereeService
	local settings = options.settings or Config.referee
	local referee = Referee.new(settings, options.walkSpeed)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	-- The characters the referee took over because they hung in the air, to give back later.
	local holding: { [number]: Model } = {}

	local function bodyOf(player: Player): (Model?, BasePart?, Humanoid?)
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
		if
			character == nil
			or character.Parent == nil
			or root == nil
			or not root:IsA("BasePart")
			or humanoid == nil
			or humanoid.Health <= 0
		then
			return nil, nil, nil
		end
		return character, root, humanoid
	end

	-- Whether something solid is right under the character's feet. Water never is.
	local function grounded(character: Model, root: BasePart, humanoid: Humanoid): boolean
		params.FilterDescendantsInstances = { character }
		local legs = legHeight(root, humanoid)
		local result = Workspace:Spherecast(
			root.Position,
			FOOT_RADIUS,
			-Vector3.yAxis * (legs + settings.groundMarginStuds),
			params
		)
		return result ~= nil and root.Position.Y - result.Position.Y - legs <= settings.groundMarginStuds
	end

	local function check()
		local now = os.clock()
		local observations: { [number]: Referee.Observation } = {}
		local bodies: { [number]: Body } = {}
		for _, player in Players:GetPlayers() do
			if not options.isJudged(player.UserId) then
				continue
			end
			local character, root, humanoid = bodyOf(player)
			if character == nil or root == nil or humanoid == nil then
				continue
			end
			observations[player.UserId] = {
				position = root.Position,
				grounded = grounded(character, root, humanoid),
				fallSpeed = -root.AssemblyLinearVelocity.Y,
				serverControlled = options.control.isHeld(character, "Airborne"),
				punchLockedUntil = options.lockedUntil(player.UserId),
			}
			bodies[player.UserId] = { player = player, character = character, root = root }
		end

		for _, verdict in referee.check(now, observations) do
			if verdict.action == "Release" then
				local held: Model? = holding[verdict.userId]
				holding[verdict.userId] = nil
				if held ~= nil then
					options.control.release(held, "Airborne")
					Log.info("Referee", `Gave {held.Name} back their movement ({verdict.details})`)
				end
				continue
			end
			local body = bodies[verdict.userId]
			if body == nil then
				continue
			end
			if verdict.action == "PutBack" and verdict.position ~= nil then
				-- The whole character moves with its root part; their screen hears about it a moment later.
				body.root.CFrame = CFrame.new(verdict.position) * body.root.CFrame.Rotation
				body.root.AssemblyLinearVelocity = Vector3.zero
			elseif verdict.action == "Hold" then
				holding[verdict.userId] = body.character
				options.control.hold(body.character, "Airborne")
			end
			Log.warn("Referee", `Put {body.player.Name} right ({verdict.reason}: {verdict.details})`)
			if options.onPutRight ~= nil then
				options.onPutRight(body.player, verdict.reason)
			end
		end
	end

	-- If one look fails, it is logged and the next one still happens.
	local loop = Safely.loop("Referee", settings.checkSeconds, check)

	return {
		punched = function(player: Player)
			local _, root = bodyOf(player)
			if root ~= nil and options.isJudged(player.UserId) then
				referee.punched(player.UserId, os.clock(), root.Position)
			end
		end,
		mayPunch = function(userId: number): boolean
			return referee.mayPunch(userId, os.clock())
		end,
		stop = function()
			task.cancel(loop)
			for userId, character in holding do
				options.control.release(character, "Airborne")
				holding[userId] = nil
			end
		end,
	}
end

return RefereeService
