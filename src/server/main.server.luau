--!strict

-- Starts the game on the server.
--
-- Players wait on the lobby island next to the arena. Once at least 2 are ready (not AFK), a 15-second countdown
-- starts; then the fighters stand on their start spots for a 3-2-1, punch each other until one is left on the platform,
-- and that player's name shows before everyone goes back to the lobby. New players punch the training dummy in the
-- lobby as their tutorial. In Studio, test fighters join every match, so a match can be played alone.
local Players = game:GetService("Players")

-- Roblox must not give anyone a character by itself: the lobby does, once a player has really arrived (see Spawner).
Players.CharacterAutoLoads = false

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AfkSwitch = require(ReplicatedStorage.Shared.Game.AfkSwitch)
local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Arena = require(script.Parent.Arena.Arena)
local DevHooks = require(script.Parent.DevHooks)
local PlayerData = require(script.Parent.Data.PlayerData)
local TestFighters = require(script.Parent.Dummies.TestFighters)
local TrainingDummy = require(script.Parent.Dummies.TrainingDummy)
local Lobby = require(script.Parent.Lobby.Lobby)
local Spawner = require(script.Parent.Lobby.Spawner)
local AfkService = require(script.Parent.Match.AfkService)
local CharacterControl = require(script.Parent.Match.CharacterControl)
local Elimination = require(script.Parent.Match.Elimination)
local Fighters = require(script.Parent.Match.Fighters)
local HitLog = require(script.Parent.Match.HitLog)
local IdleService = require(script.Parent.Match.IdleService)
local Knockdowns = require(script.Parent.Match.Knockdowns)
local MatchFlow = require(script.Parent.Match.MatchFlow)
local MatchListener = require(script.Parent.Match.MatchListener)
local MatchService = require(script.Parent.Match.MatchService)
local MatchStats = require(script.Parent.Match.MatchStats)
local PunchService = require(script.Parent.Match.PunchService)
local Sync = require(script.Parent.Sync)

-- In Studio the Output window also shows every hit and where fighters are put, for testing.
if RunService:IsStudio() then
	Log.setLevel("Debug")
end

-- The see-through copy of the arena and lobby for editing in Studio (scripts/preview.sh) makes way for the real ones.
local preview = workspace:FindFirstChild("ArenaPreview")
if preview ~= nil then
	preview:Destroy()
end

-- Player data comes first: nothing about a player is saved until their data has loaded.
local data = PlayerData.start()

local arena = Arena.build()
local lobby = Lobby.build()
local store = MatchStore.new()
local control = CharacterControl.default()
local afk = AfkService.start()
-- Who last hit each fighter, for the knock-off credit.
local hits = HitLog.new(Config.match.creditSeconds)

-- Studio only: test fighters join every match, so one person can test a whole match alone.
local testFighters = if RunService:IsStudio() and Config.dev.testFighters > 0
	then TestFighters.new(Config.dev.testFighters)
	else nil

-- These are made further down; the functions that use them only run once everything has started.
local spawner: Spawner.Spawner
local match: MatchService.Controller
local elimination: Elimination.Elimination
local punches: PunchService.PunchService

local fighters = Fighters.new(function(player: Player): boolean
	return spawner.hasArrived(player)
end, testFighters)

local knockdowns = Knockdowns.new(store, control, function(body: Model)
	-- A player knocked down while throwing a punch: the punch stops.
	local player = Players:GetPlayerFromCharacter(body)
	if player ~= nil then
		punches.cancel(player.UserId)
	end
end)

local idle = IdleService.start({ fighters = fighters, setAfk = afk.setAfk })

-- Who may punch: anyone standing, except fighters locked for the 3-2-1.
local function canPunch(player: Player): boolean
	local character = player.Character
	return character ~= nil
		and not knockdowns.isDown(character)
		and character:GetAttribute(Phase.LOCKED_ATTRIBUTE) ~= true
end

-- Who may hit whom: anyone may punch the training dummy. Fighters can only be hit by other fighters, during the fight.
-- Players in the lobby cannot be hit at all.
local function mayHit(attacker: Player, victim: Model): boolean
	if TrainingDummy.is(victim) then
		return true
	end
	local victimId = fighters.userIdOfCharacter(victim)
	return victimId ~= nil
		and match.state().phase == Phase.Fight
		and match.isAlive(attacker.UserId)
		and match.isAlive(victimId)
end

punches = PunchService.start({
	canPunch = canPunch,
	canBeHit = knockdowns.canBeHit,
	onHit = function(attacker: Player, victim: Model, _position: Vector3, direction: Vector3): boolean
		if not mayHit(attacker, victim) or not knockdowns.hit(victim, direction) then
			return false
		end
		if TrainingDummy.is(victim) then
			-- Punching the training dummy is the whole tutorial.
			data.finishTutorial(attacker)
		else
			local victimId = fighters.userIdOfCharacter(victim)
			if victimId ~= nil then
				hits.record(victimId, attacker.UserId, os.clock())
			end
		end
		local character = attacker.Character
		local from = if character ~= nil then character:GetPivot().Position else Vector3.zero
		Log.debug(
			"Punch",
			`{attacker.Name} at {from} punched {victim.Name} at {victim:GetPivot().Position} ({math.floor(
				(victim:GetPivot().Position - from).Magnitude
			)} studs)`
		)
		return true
	end,
	onPunched = function(player: Player)
		idle.punched(player.UserId)
	end,
})

-- Every match starts with nobody having hit anybody.
local hitReset: MatchListener.Listener = {
	onStateChanged = function(state, previous)
		if state.phase == Phase.Intro and previous.phase ~= Phase.Intro then
			hits.clear()
		end
	end,
}

local flow = MatchFlow.new({
	arena = arena,
	fighters = fighters,
	testFighters = testFighters,
	control = control,
	resetDamage = knockdowns.resetDamage,
	toLobby = function(player: Player)
		spawner.toLobby(player)
	end,
	onTestFighter = function(userId: number, body: Model)
		elimination.watch(userId, body)
	end,
	onTestFighterFailed = function(userId: number)
		match.eliminate(userId, nil, os.clock())
	end,
})

match = MatchService.start(
	store,
	{ hitReset, flow, idle, MatchStats.new(data, fighters) },
	fighters,
	afk.isAfk,
	Config.match
)

elimination = Elimination.start({
	match = match,
	fighters = fighters,
	waterTop = arena.waterTop,
	isOnLobby = lobby.isStandingOn,
	creditFor = hits.creditFor,
	backToLobby = function(_player: Player, character: Model)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if humanoid ~= nil and root ~= nil and root:IsA("BasePart") then
			character:PivotTo(lobby.spawnFrame(humanoid.HipHeight, root.Size.Y))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end,
	removeBodySeconds = Config.match.removeBodySeconds,
})

-- Every screen sees the match and everyone's damage; only the player themselves sees their own data and AFK switch.
local sync = Sync.start()
sync.provide(function(): { [string]: () -> any }
	return table.clone(store.getters)
end)
sync.provide(function(player: Player): { [string]: () -> any }?
	if not data.waitUntilLoaded(player) then
		return nil
	end
	local getter = data.viewGetter(player)
	return if getter ~= nil then { [PlayerProfile.syncKey(player.UserId)] = getter } else nil
end)
sync.provide(function(player: Player): { [string]: () -> any }?
	local getter = afk.viewGetter(player)
	return if getter ~= nil then { [AfkSwitch.key(player.UserId)] = getter } else nil
end)

TrainingDummy.start(arena.waterTop, function()
	knockdowns.resetDamage(TrainingDummy.bodyId)
end)

-- Studio only: a test can hit any body as if it was punched (see DevHooks).
DevHooks.add("Hit", function(body: Model, direction: Vector3): boolean
	return knockdowns.hit(body, direction)
end)

-- Last, once everything above is ready: players get their characters.
spawner = Spawner.start({
	keepsWatching = match.isOut,
	respawnSeconds = Config.lobby.respawnSeconds,
	onCharacter = function(player: Player, character: Model)
		elimination.watch(player.UserId, character)
	end,
})

Log.info("Main", "Punch Them Off server started (stage 4: lobby and match flow)")
