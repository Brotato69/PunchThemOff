--!strict

-- The server side of punching. A player's screen only says "I pressed punch"; the server checks they may punch, sends
-- the glove out from where it sees them, and decides on its own what the glove hits, and when two gloves clash. Avatars
-- keep the size and shape their players chose: they are hit where their real body parts are (see AdaptiveHitboxes), and
-- hold their glove in front of their own chest (see AvatarGeometry). The glove and its reach are the same for everyone.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local Net = require(ReplicatedStorage.Shared.Net)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local PositionHistory = require(script.Parent.PositionHistory)
local Punches = require(script.Parent.Punches)

local PunchService = {}

-- Models with this tag can be punched even though no player owns them (the training dummy, test fighters).
PunchService.punchableTag = Damages.PUNCHABLE_TAG

export type Options = {
	-- Whether this player may punch right now (for example, not while flying from a hit). Nil: always.
	canPunch: ((player: Player) -> boolean)?,
	-- Whether this body can be hit right now (for example, not while protected after getting up). Nil: always.
	canBeHit: ((body: Model) -> boolean)?,
	-- Whether the one with this id may hit this body or target right now (see Punches.Options). Nil: always.
	mayHit: ((attackerId: number, victim: Model) -> boolean)?,
	-- Told about every hit the server decides on, with the puncher's id (a player's, or a test fighter's) and where the
	-- glove touched; answers with the damage the victim has now if the hit counted (0 for something without damage, like a
	-- Punch Park target),
	-- or nil if it did not. Only a hit that counted is shown on the screens, and only then is the punch no miss. Nil:
	-- every hit counts, with no damage.
	onHit: ((attackerId: number, victim: Model, position: Vector3, direction: Vector3) -> number?)?,
	-- Told every time a player's punch starts.
	onPunched: ((player: Player) -> ())?,
	-- Whether the gloves of these two (players' or test fighters' ids) may clash right now (both are fighting). Nil: any
	-- two may.
	mayClash: ((a: number, b: number) -> boolean)?,
	-- Told about every glove clash the server decides on (nobody is hit; see Punches.Clash), before every screen is.
	onClash: ((clash: Punches.Clash) -> ())?,
	-- Things that are no character but can be punched right now (Punch Park's targets), each with where it was over
	-- the last `window` seconds. Nil: none.
	targets: ((window: number) -> { Punches.Body })?,
}

export type PunchService = {
	-- Stops the punch this player (or test fighter) has out, if any (they were knocked down while throwing it).
	cancel: (userId: number) -> (),
	-- Until when this player's latest punch keeps them in place (os.clock()), or nil before their first.
	lockedUntil: (userId: number) -> number?,
	-- Studio tests only: makes a body that is no player (a test fighter with this id) throw a punch, as if it had
	-- pressed punch. Returns whether the punch started.
	punchAs: (id: number, body: Model) -> boolean,
	stop: () -> (),
}

-- The Humanoid and the root part of a living body. Nil for a body that is dead or has no root part.
local function livingBody(model: Model): (Humanoid?, BasePart?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	return humanoid, root
end

-- Every body that can be hit: the characters of all players, and the tagged dummies.
local function everyBody(): { Model }
	local bodies: { Model } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil and character.Parent ~= nil then
			table.insert(bodies, character)
		end
	end
	for _, tagged in CollectionService:GetTagged(PunchService.punchableTag) do
		if tagged:IsA("Model") and tagged:IsDescendantOf(workspace) then
			table.insert(bodies, tagged)
		end
	end
	return bodies
end

-- Starts listening for punches.
function PunchService.start(options: Options?): PunchService
	local glove = Config.glove
	local canPunch = if options ~= nil then options.canPunch else nil
	local canBeHit = if options ~= nil then options.canBeHit else nil
	local onHit = if options ~= nil then options.onHit else nil
	local onPunched = if options ~= nil then options.onPunched else nil
	local targets = if options ~= nil then options.targets else nil
	local onClash = if options ~= nil then options.onClash else nil
	local punches = Punches.new(glove, {
		mayClash = if options ~= nil then options.mayClash else nil,
		mayHit = if options ~= nil then options.mayHit else nil,
	})
	-- Keep a little more than the forgiveness window, so the oldest sample needed is always there.
	local history = PositionHistory.new(glove.lagForgiveness + 0.2)

	-- Sends the glove of the body with this id out, straight ahead from where the server sees it. Its direction is
	-- fixed from now on: turning while the glove is out does not sweep it sideways.
	local function startPunch(id: number, body: Model): boolean
		local humanoid, root = livingBody(body)
		if humanoid == nil or root == nil then
			return false
		end
		local direction = PunchRules.flatDirection(root.CFrame.LookVector)
		local middle = AvatarGeometry.punchOrigin(body, humanoid, direction)
		if middle == nil then
			return false
		end
		local held = PunchRules.heldPosition(middle, direction, glove)
		return punches.start(id, body, os.clock(), held, direction)
	end

	local stopPunch = Net.punch:connect(function(player: Player)
		local character = player.Character
		if character == nil or (canPunch ~= nil and not canPunch(player)) then
			return
		end
		if startPunch(player.UserId, character) then
			Net.punched:fireAllExcept(player, player.UserId)
			if onPunched ~= nil then
				onPunched(player)
			end
		end
	end)

	local heartbeat = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local bodies: { Punches.Body } = {}
		for _, model in everyBody() do
			local humanoid = livingBody(model)
			local snapshot = if humanoid ~= nil then AdaptiveHitboxes.capture(model, humanoid) else nil
			if snapshot ~= nil and #snapshot.boxes > 0 then
				history.record(model, now, snapshot)
				if canBeHit == nil or canBeHit(model) then
					table.insert(bodies, {
						kind = "Avatar",
						model = model,
						snapshots = history.since(model, now - glove.lagForgiveness),
					})
				end
			end
		end
		history.prune(now)
		if targets ~= nil then
			for _, target in targets(glove.lagForgiveness) do
				table.insert(bodies, target)
			end
		end

		local hits, clashes = punches.step(now, bodies)
		for _, hit in hits do
			local damage = if onHit ~= nil then onHit(hit.attacker, hit.victim, hit.position, hit.direction) else 0
			if damage ~= nil then
				punches.landed(hit.attacker)
				Net.hit:fireAll(hit.attacker, hit.victim, hit.position, damage)
			end
		end
		for _, clash in clashes do
			if onClash ~= nil then
				onClash(clash)
			end
			Net.clash:fireAll(clash.attackers, clash.point)
		end
	end)

	local leaving = Players.PlayerRemoving:Connect(function(player: Player)
		punches.forget(player.UserId)
	end)

	return {
		cancel = punches.cancel,
		lockedUntil = punches.lockedUntil,
		punchAs = function(id: number, body: Model): boolean
			if not startPunch(id, body) then
				return false
			end
			Net.punched:fireAll(id)
			return true
		end,
		stop = function()
			stopPunch()
			heartbeat:Disconnect()
			leaving:Disconnect()
		end,
	}
end

return PunchService
