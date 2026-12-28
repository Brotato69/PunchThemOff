--!strict

-- Starts the game on the server.
--
-- Players wait on the lobby island next to the arena. Once at least 2 are ready (not AFK), a 15-second countdown
-- starts; then the fighters stand on their start spots for a 3-2-1, punch each other until one is left on the platform
-- (which falls away section by section from 25 s; two gloves that meet on their way out clash, and both players hop
-- back), and that player's name shows before everyone goes back to the lobby, where each fighter sees what the match
-- paid them in coins and XP. New players punch the training dummy in the lobby as their tutorial, anyone waiting can
-- play Punch Park there, and a board shows who won the most matches this week. Coins buy cosmetics in the shop, and
-- players choose what they wear in the Locker; everyone sees it. Matches also fill the seasonal Battle Pass and the
-- daily and weekly quests, whose rewards are given as they are earned, and finishing every weekly quest gives a box. In
-- Studio, test fighters join every match, so a match can be played alone.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

-- Roblox must not give anyone a character by itself: the lobby does, once a player has really arrived (see Spawner).
Players.CharacterAutoLoads = false

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AfkSwitch = require(ReplicatedStorage.Shared.Game.AfkSwitch)
local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local GameAnalytics = require(script.Parent.Analytics.GameAnalytics)
local Arena = require(script.Parent.Arena.Arena)
local TileFall = require(script.Parent.Arena.TileFall)
local DevHooks = require(script.Parent.DevHooks)
local PlayerData = require(script.Parent.Data.PlayerData)
local SettingsService = require(script.Parent.Data.SettingsService)
local TestFighters = require(script.Parent.Dummies.TestFighters)
local TrainingDummy = require(script.Parent.Dummies.TrainingDummy)
local FirstPunch = require(script.Parent.Lobby.FirstPunch)
local FirstPunchRules = require(ReplicatedStorage.Shared.Game.FirstPunchRules)
local LaunchChecks = require(script.Parent.LaunchChecks)
local Lobby = require(script.Parent.Lobby.Lobby)
local PunchPark = require(script.Parent.Lobby.ParkGames.Controller)
local Spawner = require(script.Parent.Lobby.Spawner)
local WinsBoard = require(script.Parent.Lobby.WinsBoard)
local AfkService = require(script.Parent.Match.AfkService)
local BackToLobby = require(script.Parent.Match.BackToLobby)
local CharacterControl = require(script.Parent.Match.CharacterControl)
local ClashHops = require(script.Parent.Match.ClashHops)
local Elimination = require(script.Parent.Match.Elimination)
local FeedService = require(script.Parent.Match.FeedService)
local Fighters = require(script.Parent.Match.Fighters)
local HitLog = require(script.Parent.Match.HitLog)
local IdleService = require(script.Parent.Match.IdleService)
local Knockdowns = require(script.Parent.Match.Knockdowns)
local MatchFlow = require(script.Parent.Match.MatchFlow)
local MatchListener = require(script.Parent.Match.MatchListener)
local MatchService = require(script.Parent.Match.MatchService)
local PayoutService = require(script.Parent.Match.PayoutService)
local PunchService = require(script.Parent.Match.PunchService)
local Punches = require(script.Parent.Match.Punches)
local Referee = require(script.Parent.Match.Referee)
local RefereeService = require(script.Parent.Match.RefereeService)
local ProgressService = require(script.Parent.Progress.ProgressService)
local CosmeticsService = require(script.Parent.Shop.CosmeticsService)
local GamePasses = require(script.Parent.Shop.GamePasses)
local Receipts = require(script.Parent.Shop.Receipts)
local FriendBonusService = require(script.Parent.Social.FriendBonusService)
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
-- The switches players set in their settings window are saved with their data.
SettingsService.start(data)
-- A player with a friend in the server earns a few percent more coins from a match.
local friends = FriendBonusService.start()
-- Made further down; what Punch Park tells it only happens once everything has started.
local analytics: GameAnalytics.GameAnalytics

local arena = Arena.build()
-- From 25 s into a fight, the platform falls away section by section, so every fight ends.
local tileFall = TileFall.new(arena)
local lobby = Lobby.build()
-- The lobby mini-game. Its best scores are saved and it pays a few coins, but it never counts toward match stats.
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
local referee: RefereeService.RefereeService

-- Who can be put in a match: a player who is really there, with their own data. (Without it, a match could not be counted
-- or paid.)
local fighters = Fighters.new(function(player: Player): boolean
	return spawner.hasArrived(player) and data.isReady(player)
end, testFighters)

-- The hop back from a glove clash: the server moves the players in it for a moment.
local hops = ClashHops.start({ control = control })

-- PUNCH_PARK_V1_INTEGRATION
local park = PunchPark.start({
	record = data.recordParkMode,
	bestOf = data.parkModeBest,
	onPaid = function(player: Player, coins: number, balance: number)
		analytics.parkPaid(player, coins, balance)
	end,
	canStart = function(player: Player): boolean
		return match ~= nil and not match.isAlive(player.UserId) and data.parkModeBest(player, "PopUpPunch") ~= nil
	end,
	api = {
		punchFrom = function(id, model, origin, direction)
			return if punches ~= nil then punches.punchFrom(id, model, origin, direction) else nil
		end,
		cancelLauncher = function(id)
			if punches ~= nil then
				punches.forgetLauncher(id)
			end
		end,
		bump = function(body, point)
			hops.hop(body, point)
		end,
	},
})
local knockdowns = Knockdowns.new(store, control, function(body: Model)
	-- Knocked down while throwing a punch: the punch stops.
	local id = fighters.userIdOfCharacter(body)
	if id ~= nil then
		punches.cancel(id)
	end
end, function(body: Model)
	-- Hit while hopping back from a clash: the hit ends the hop.
	hops.stop(body)
end)

local idle = IdleService.start({ fighters = fighters, setAfk = afk.setAfk })
analytics = GameAnalytics.start(data, fighters)

-- Every fighter is paid for the match when it ends, or as they leave the game before that (just before their data is
-- saved).
local payouts = PayoutService.new({
	data = data,
	fighters = fighters,
	tookPart = idle.tookPart,
	hasFriend = friends.hasFriend,
	report = analytics.paid,
})
data.onLeaving(payouts.leaving)

-- The weekly wins leaderboard in the lobby.
local winsBoard = WinsBoard.start({ isTestFighter = fighters.isTestFighter })

-- Who may punch: anyone standing, except fighters locked for the 3-2-1, a fighter hopping back from a clash (until they
-- land), and a fighter the referee just put right.
local function canPunch(player: Player): boolean
	local character = player.Character
	return character ~= nil
		and not knockdowns.isDown(character)
		and not hops.isHopping(character)
		and character:GetAttribute(Phase.LOCKED_ATTRIBUTE) ~= true
		and referee.mayPunch(player)
end

-- Who may hit whom: anyone may punch the training dummy. Fighters can only be hit by other fighters, during the fight.
-- Players in the lobby cannot be hit at all.
-- GLOVE_BAY_V1_INTEGRATION
local firstPunch = FirstPunch.start({
	lobby = lobby.model,
	waterTop = arena.waterTop,
	canPractice = function(player: Player): boolean
		return match ~= nil and not match.isAlive(player.UserId)
	end,
	onFirstHit = function(player: Player)
		if data.waitUntilLoaded(player) and data.finishTutorial(player, FirstPunchRules.REWARD) then
			analytics.tutorialDone(player)
		end
	end,
})

local function mayHit(attackerId: number, victim: Model): boolean
	if TrainingDummy.is(victim) then
		return true
	end
	local victimId = fighters.userIdOfCharacter(victim)
	return victimId ~= nil
		and match.state().phase == Phase.Fight
		and match.isAlive(attackerId)
		and match.isAlive(victimId)
end

-- Whose gloves may clash: two fighters, during the fight. Nobody in the lobby clashes, and the training dummy has no
-- glove.
local function mayClash(a: number, b: number): boolean
	return match.state().phase == Phase.Fight and match.isAlive(a) and match.isAlive(b)
end

punches = PunchService.start({
	canPunch = canPunch,
	canBeHit = knockdowns.canBeHit,
	mayHit = function(attackerId: number, victim: Model): boolean
		if park.isLauncher(attackerId) then
			return park.launcherMayHit(attackerId, victim)
		end
		if firstPunch and firstPunch.owns(victim) then
			return firstPunch.canHit(attackerId, victim)
		end
		return if park.owns(victim) then park.canHit(attackerId, victim) else mayHit(attackerId, victim)
	end,
	targets = function(): { Punches.Body }
		local targets = park.bodies()
		if firstPunch then
			for _, target in firstPunch.bodies() do
				table.insert(targets, target)
			end
		end
		return targets
	end,
	onHit = function(attackerId: number, victim: Model, position: Vector3, direction: Vector3): number?
		if park.isLauncher(attackerId) then
			return if park.launcherHit(attackerId, victim, position, direction) then 0 else nil
		end
		if park.owns(victim) then
			return if park.hit(attackerId, victim, direction) then 0 else nil
		end
		if firstPunch and firstPunch.owns(victim) then
			return if firstPunch.hit(attackerId, victim) then 0 else nil
		end
		local damage = if mayHit(attackerId, victim) then knockdowns.hit(victim, direction) else nil
		if damage == nil then
			return nil
		end
		if TrainingDummy.is(victim) then
			-- Punching the training dummy is the whole tutorial.
			local attacker = Players:GetPlayerByUserId(attackerId)
			if attacker ~= nil and data.finishTutorial(attacker) then
				analytics.tutorialDone(attacker)
			end
		else
			local victimId = fighters.userIdOfCharacter(victim)
			if victimId ~= nil then
				hits.record(victimId, attackerId, os.clock())
				-- Being thrown is not walking: it does not count as taking part.
				idle.pushed(victimId)
				analytics.landed(attackerId)
			end
		end
		local character = fighters.characterOf(attackerId)
		local from = if character ~= nil then character:GetPivot().Position else Vector3.zero
		local to = victim:GetPivot().Position
		Log.debug(
			"Punch",
			`{fighters.nameOf(attackerId) or attackerId} at {from} punched {victim.Name} at {to} ({math.floor(
				(to - from).Magnitude
			)} studs)`
		)
		return damage
	end,
	onPunched = function(player: Player)
		referee.punched(player)
		idle.punched(player.UserId)
		analytics.thrown(player.UserId)
	end,
	mayClash = function(a, b)
		return park.mayClash(a, b) or (not park.isLauncher(a) and not park.isLauncher(b) and mayClash(a, b))
	end,
	-- A glove clash: nobody is hurt, and everyone in it hops back from where the gloves met. If one of them falls in the
	-- water soon after, the one whose glove met theirs gets the knock-off (unless someone hits them after). A clash
	-- itself earns nothing.
	onClash = function(clash: Punches.Clash)
		if park.clash(clash) then
			return
		end
		local now = os.clock()
		local names: { string } = {}
		for _, id in clash.attackers do
			local partner = clash.partners[id]
			if partner ~= nil then
				hits.record(id, partner, now)
			end
			-- Hopping back is not walking: it does not count as taking part.
			idle.pushed(id)
			local body: Model? = clash.bodies[id]
			if body ~= nil then
				hops.hop(body, clash.point)
			end
			table.insert(names, fighters.nameOf(id) or tostring(id))
		end
		analytics.clashed(clash.attackers)
		Log.debug("Punch", `Glove clash: {table.concat(names, ", ")} at {clash.point}`)
	end,
})

-- A knocked-out player can go back to the lobby instead of watching; they start there at 0% again.
local backToLobby = BackToLobby.start({
	isOut = function(userId: number): boolean
		return match.isOut(userId)
	end,
	goBack = function(player: Player)
		knockdowns.resetDamage(tostring(player.UserId))
		spawner.toLobby(player)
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
		-- Players who already went back to the lobby stay where they are.
		if not backToLobby.isBackInLobby(player) then
			spawner.toLobby(player)
		end
	end,
	onTestFighter = function(userId: number, body: Model)
		elimination.watch(userId, body)
	end,
	onTestFighterFailed = function(userId: number)
		match.eliminate(userId, nil, os.clock())
	end,
})

match = MatchService.start(store, {
	hitReset,
	backToLobby.listener,
	park.listener,
	tileFall.listener,
	flow,
	idle,
	payouts,
	analytics,
	winsBoard,
	-- Every screen's knock-off feed.
	FeedService.new(fighters.nameOf),
}, fighters, afk.isAfk, Config.match)

-- The referee: a fighter's own computer moves their character, so the server watches where every fighter really is
-- during a fight, and puts right one who moves while their glove is out, runs too fast, teleports or hangs in the air.
referee = RefereeService.start({
	control = control,
	isJudged = function(userId: number): boolean
		return match.state().phase == Phase.Fight and match.isAlive(userId) and not fighters.isTestFighter(userId)
	end,
	lockedUntil = punches.lockedUntil,
	walkSpeed = StarterPlayer.CharacterWalkSpeed,
	onPutRight = function(player: Player, reason: Referee.Reason)
		-- Whatever punch they had out was thrown from the wrong place.
		punches.callOff(player)
		analytics.putRight(player, reason)
	end,
})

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
			character:PivotTo(lobby.spawnFrame(AvatarGeometry.hipHeight(humanoid), root.Size.Y))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end,
	removeBodySeconds = Config.match.removeBodySeconds,
	missingBodySeconds = Config.match.missingBodySeconds,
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

-- The coin shop and the Locker: the server checks every purchase and every change of cosmetics, and puts what each
-- player wears on them for every screen to see.
local cosmetics = CosmeticsService.start({
	data = data,
	inMatch = function(userId: number): boolean
		return match.isAlive(userId)
	end,
	onBought = analytics.bought,
})

-- What Robux buys: the coin bundles, the coin boost and the premium pass are paid once they are safely saved, and the
-- exclusive cosmetics come with their game passes.
Receipts.start({ data = data, onPaid = analytics.purchased })
GamePasses.start({
	data = data,
	wear = function(player: Player, category, id: string)
		cosmetics.wear(player, category, id)
	end,
	inMatch = function(userId: number): boolean
		return match.isAlive(userId)
	end,
})

-- The Battle Pass, the quests and the boxes: a screen can only ask to open a box the player has, and say it looked at
-- the pass. Their rewards are given when a match is counted (see PayoutService).
ProgressService.start({
	data = data,
	inMatch = function(userId: number): boolean
		return match.isAlive(userId)
	end,
	onBoxOpened = analytics.boxOpened,
})

if not firstPunch then
	TrainingDummy.start(arena.waterTop, function()
		knockdowns.resetDamage(TrainingDummy.bodyId)
	end)
end

-- Studio only: a test can hit any body as if it was punched, and make a test fighter throw a punch (see DevHooks).
DevHooks.add("Hit", function(body: Model, direction: Vector3): boolean
	return knockdowns.hit(body, direction) ~= nil
end)
DevHooks.add("Punch", function(body: Model): boolean
	local id = fighters.userIdOfCharacter(body)
	if id == nil or not fighters.isTestFighter(id) or knockdowns.isDown(body) or hops.isHopping(body) then
		return false
	end
	return punches.punchAs(id, body)
end)
-- Studio only: sets a body's damage, to measure how far a hit throws at any damage (see docs/codex/BALANCING-PLAN.md).
DevHooks.add("Damage", function(body: Model, percent: number): boolean
	local player = Players:GetPlayerFromCharacter(body)
	local id = Damages.bodyId(body, if player ~= nil then player.UserId else nil)
	if id == nil then
		return false
	end
	store.setDamages(Damages.with(store.damages(), id, percent))
	return true
end)
-- Studio only: tries out another value for a tunable number while playing (not saved; see Config).
DevHooks.add("Tune", function(section: string, key: string, value: any): boolean
	local settings = (Config :: any)[section]
	if type(settings) ~= "table" or type(settings[key]) ~= type(value) then
		return false
	end
	settings[key] = value
	return true
end)

-- Last, once everything above is ready: players get their characters.
spawner = Spawner.start({
	keepsWatching = backToLobby.keepsWatching,
	respawnSeconds = Config.lobby.respawnSeconds,
	retrySeconds = Config.lobby.respawnRetrySeconds,
	spawnPad = lobby.spawnPad,
	placeOnArrival = function(player: Player, character: Model)
		if lobby.model.Name ~= "GloveBay" or match.isAlive(player.UserId) then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and root:IsA("BasePart") and player.Character == character then
			character:PivotTo(lobby.spawnFrame(AvatarGeometry.hipHeight(humanoid), root.Size.Y))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end,
	onCharacter = function(player: Player, character: Model)
		elimination.watch(player.UserId, character)
	end,
})

Log.info("Main", "Punch Them Off server started (stage 10: Robux offers)")

-- Studio only: what the owner still has to do before the game goes live.
if RunService:IsStudio() then
	local toDo = LaunchChecks.toDo({
		at = os.time(),
		serverSize = Players.MaxPlayers,
		matchSize = Config.match.maxPlayers,
		robux = Config.robux,
	})
	for index, line in toDo do
		Log.info("Launch", `Before going live, {index} of {#toDo}: {line}`)
	end
end
