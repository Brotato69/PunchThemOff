--!strict

-- The server side of punching. A player's screen only says "I pressed punch"; the server checks they may punch, works
-- out where their glove goes from what it sees of them (see PunchAim), and decides on its own what the glove hits, and
-- when two gloves clash. A punch that is not allowed, or is stopped, is taken back on the puncher's screen.
--
-- Avatars keep the size and shape their players chose: they are hit where their real body parts are (see
-- AdaptiveHitboxes), and hold their glove in front of their own chest (see AvatarGeometry). The glove and its reach are
-- the same for everyone.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local Net = require(ReplicatedStorage.Shared.Net)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local RateLimiter = require(ReplicatedStorage.Shared.Game.RateLimiter)
local Airtime = require(script.Parent.Airtime)
local PositionHistory = require(script.Parent.PositionHistory)
local PunchAim = require(script.Parent.PunchAim)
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
	-- glove touched; answers with the damage the victim has now if the hit counted (0 for something without damage, like
	-- a Punch Park target), or nil if it did not. Only a hit that counted is shown on the screens, and only then is the
	-- punch no miss. Nil: every hit counts, with no damage.
	onHit: ((attackerId: number, victim: Model, position: Vector3, direction: Vector3) -> number?)?,
	-- Told every time a player's punch starts.
	onPunched: ((player: Player) -> ())?,
	-- Whether the gloves of these two (players' or test fighters' ids) may clash right now (both are fighting). Nil: any
	-- two may.
	mayClash: ((a: number, b: number) -> boolean)?,
	-- Told about every glove clash the server decides on (nobody is hit; see Punches.Clash), before every screen is.
	onClash: ((clash: Punches.Clash) -> ())?,
	-- Things that are no character but can be punched right now (Punch Park's targets). Nil: none.
	targets: (() -> { Punches.Body })?,
}

export type PunchService = {
	-- Stops the punch this player (or test fighter) has out, if any (they were knocked down while throwing it).
	cancel: (userId: number) -> (),
	-- The referee put this player right: the punch they have out hits nothing more (their screen hears so), and where
	-- they were seen before is forgotten, so nothing is judged by a place they should never have been in.
	callOff: (player: Player) -> (),
	-- Until when this player's latest punch keeps them in place (os.clock()), or nil before their first.
	lockedUntil: (userId: number) -> number?,
	-- Studio tests only: makes a body that is no player (a test fighter with this id) throw a punch, as if it had
	-- pressed punch. Returns whether the punch started.
	punchAs: (id: number, body: Model) -> boolean,
	-- Reserved server-only stationary launcher; never exposed through Net.
	punchFrom: (id: number, body: Model, origin: Vector3, direction: Vector3) -> number?,
	forgetLauncher: (id: number) -> (),
	stop: () -> (),
}

-- A body nobody can hit right now.
local UNTOUCHABLE = AdaptiveHitboxes.snapshot({})

-- What the server sees of a body that can punch. Nil for one that cannot: it is dead, or has no chest to hold the glove
-- in front of.
local function sightingOf(body: Model): PunchAim.Sighting?
	local humanoid, root = Bodies.living(body)
	if humanoid == nil or root == nil then
		return nil
	end
	local facing = PunchRules.flatDirection(root.CFrame.LookVector)
	local middle = AvatarGeometry.punchOrigin(body, humanoid, facing)
	if middle == nil then
		return nil
	end
	local velocity = root.AssemblyLinearVelocity
	return {
		position = root.Position,
		facing = facing,
		held = PunchRules.heldPosition(middle, facing, Config.glove),
		speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude,
		rising = velocity.Y,
		turning = math.abs(root.AssemblyAngularVelocity.Y),
		steering = humanoid.MoveDirection,
		air = Airtime.of(humanoid),
	}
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
	local limiter = RateLimiter.new({ punch = glove.pressLimit })
	local aims = PunchAim.new(glove, Workspace.Gravity, StarterPlayer.CharacterWalkSpeed)
	-- The body each puncher was last seen in.
	local seenIn: { [number]: Model } = {}
	-- A punch may be followed anew up to `settleSeconds` after it started, against where everyone was up to
	-- `lagForgiveness` before that. A little more is kept, so the oldest sample needed is always there.
	local history = PositionHistory.new(glove.settleSeconds + glove.lagForgiveness + 0.1)

	-- Notes what the server sees now of the body of the player (or test fighter) with this id.
	local function see(id: number, body: Model, now: number, sighting: PunchAim.Sighting)
		if seenIn[id] ~= body then
			-- A new body: the punch of the old one is over.
			punches.cancel(id)
			aims.forget(id)
			seenIn[id] = body
		end
		aims.see(id, now, sighting)
	end

	-- Sends the glove of the body with this id out. `press`: the number its player's screen gave the punch (nil for a
	-- test fighter). Returns whether the punch started.
	local function startPunch(id: number, body: Model, press: number?): boolean
		local now = os.clock()
		local sighting = sightingOf(body)
		if sighting == nil then
			return false
		end
		see(id, body, now, sighting)
		if not punches.start(id, body, now, press) then
			return false
		end
		local aim = aims.pressed(id, now)
		if aim ~= nil then
			punches.aim(id, aim)
		end
		return true
	end

	local stopPunch = Net.punch:connect(function(player: Player, press: number)
		-- (No real screen presses this often, so nobody is told.)
		if not limiter.allow(player.UserId, "punch", os.clock()) then
			return
		end
		local character = player.Character
		local allowed = character ~= nil and (canPunch == nil or canPunch(player))
		if character == nil or not allowed or not startPunch(player.UserId, character, press) then
			Net.punchStopped:fire(player, press)
			return
		end
		Net.punched:fireAllExcept(player, player.UserId)
		if onPunched ~= nil then
			onPunched(player)
		end
	end)

	local heartbeat = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		-- First the punchers: a glove may turn out to go out from another place, or another way.
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local sighting = if character ~= nil then sightingOf(character) else nil
			if character ~= nil and sighting ~= nil then
				see(player.UserId, character, now, sighting)
				local aim = aims.look(player.UserId, now, punches.hasHit(player.UserId))
				if aim ~= nil then
					punches.aim(player.UserId, aim)
				end
			end
		end

		-- Then everyone who can be hit.
		local bodies: { Punches.Body } = {}
		for _, model in everyBody() do
			local humanoid = Bodies.living(model)
			local hittable = humanoid ~= nil and (canBeHit == nil or canBeHit(model))
			-- Noted also while nobody can hit it, so a punch that is followed anew does not hit it at that time either.
			local snapshot = if humanoid ~= nil and hittable
				then AdaptiveHitboxes.capture(model, humanoid)
				else UNTOUCHABLE
			history.record(model, now, snapshot)
			if #snapshot.boxes > 0 then
				table.insert(bodies, {
					kind = "Avatar",
					model = model,
					during = function(from: number, to: number): { AdaptiveHitboxes.Snapshot }
						return history.during(model, from, to)
					end,
				})
			end
		end
		history.prune(now)
		if targets ~= nil then
			for _, target in targets() do
				table.insert(bodies, target)
			end
		end

		local hits, clashes = punches.step(now, bodies)
		for _, hit in hits do
			local damage = if onHit ~= nil then onHit(hit.attacker, hit.victim, hit.position, hit.direction) else 0
			if damage ~= nil then
				punches.landed(hit.attacker)
				Net.hit:fireAll(hit.attacker, hit.victim, hit.position, damage, hit.press)
			end
		end
		for _, clash in clashes do
			if onClash ~= nil then
				onClash(clash)
			end
			Net.clash:fireAll(clash.attackers, clash.point, clash.presses)
		end
	end)

	local leaving = Players.PlayerRemoving:Connect(function(player: Player)
		punches.forget(player.UserId)
		aims.forget(player.UserId)
		limiter.forget(player.UserId)
		seenIn[player.UserId] = nil
	end)

	return {
		cancel = function(userId: number)
			punches.cancel(userId)
		end,
		callOff = function(player: Player)
			local press = punches.cancel(player.UserId)
			if press ~= nil then
				Net.punchStopped:fire(player, press)
			end
			aims.forget(player.UserId)
			if player.Character ~= nil then
				history.forget(player.Character)
			end
		end,
		lockedUntil = punches.lockedUntil,
		punchFrom = function(id: number, body: Model, origin: Vector3, direction: Vector3): number?
			if id ~= -900001 or not body:IsDescendantOf(Workspace) then
				return nil
			end
			local now = os.clock()
			if not punches.start(id, body, now, nil) then
				return nil
			end
			punches.aim(id, {
				direction = PunchRules.flatDirection(direction),
				heldAt = function(_elapsed)
					return origin
				end,
			})
			return now
		end,
		forgetLauncher = function(id: number)
			if id == -900001 then
				punches.forget(id)
			end
		end,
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
