--!strict

-- Starts the game on the server.
--
-- Stage 1 (arena): builds the arena and puts every player on a start spot. Touching the water puts a player out.
-- There is no lobby or match yet (stage 4), so for testing a player who is out comes back on a free start spot after
-- Config.testRespawnDelay seconds, at 0% damage.
--
-- Stage 2 (glove): players punch; the server decides what each punch hits.
--
-- Stage 3 (damage and knockback): a hit adds damage and throws the body limp along the punch, further the more damage
-- it has. In Studio a practice dummy stands in the middle to punch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local FightState = require(ReplicatedStorage.Shared.Game.FightState)
local Log = require(ReplicatedStorage.Shared.Log)
local Arena = require(script.Parent.Arena.Arena)
local CharacterControl = require(script.Parent.Match.CharacterControl)
local DevHooks = require(script.Parent.DevHooks)
local Knockdowns = require(script.Parent.Match.Knockdowns)
local PracticeDummy = require(script.Parent.Arena.PracticeDummy)
local PunchService = require(script.Parent.Match.PunchService)
local SpotKeeper = require(script.Parent.Arena.SpotKeeper)
local Sync = require(script.Parent.Sync)
local WaterWatch = require(script.Parent.Match.WaterWatch)

-- The see-through copy of the arena for editing in Studio (scripts/preview.sh) makes way for the real one.
local preview = workspace:FindFirstChild("ArenaPreview")
if preview ~= nil then
	preview:Destroy()
end

local arena = Arena.build()
local spots = SpotKeeper.new(arena.spotCount)
local fight = FightState.new()

-- Every screen sees everyone's damage.
local sync = Sync.start()
sync.provide(function()
	return { [FightState.damagesKey] = fight.damages }
end)

Players.RespawnTime = Config.testRespawnDelay

-- (Set just below; a knocked-down player's punch in flight is stopped through it.)
local punches: PunchService.PunchService

local knockdowns = Knockdowns.new(fight, CharacterControl.default(), function(body: Model)
	local player = Players:GetPlayerFromCharacter(body)
	if player ~= nil then
		punches.cancel(player.UserId)
	end
end)

punches = PunchService.start({
	canPunch = function(player: Player): boolean
		local character = player.Character
		return character ~= nil and not knockdowns.isDown(character)
	end,
	canBeHit = knockdowns.canBeHit,
	onHit = function(attacker: Player, victim: Model, _position: Vector3, direction: Vector3): boolean
		local counted = knockdowns.hit(victim, direction)
		if counted then
			Log.info("Punch", `{attacker.Name} punched {victim.Name}`)
		end
		return counted
	end,
})

-- Studio only: a test can hit any body as if it was punched (see DevHooks).
DevHooks.add("Hit", function(body: Model, direction: Vector3): boolean
	return knockdowns.hit(body, direction)
end)

local function placeOnSpot(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") or root == nil or not root:IsA("BasePart") then
		return
	end
	local index = spots.take(player.UserId)
	if index == nil then
		Log.warn("Arena", `no free start spot for {player.Name}`)
		return
	end
	-- Wait a frame so Roblox has finished putting the character together before moving it.
	task.defer(function()
		if character.Parent ~= nil then
			character:PivotTo(arena.standOn(index, humanoid.HipHeight, root.Size.Y))
		end
	end)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		-- Test mode: a new character starts again at 0%. (From stage 4, damage is reset for every match instead.)
		knockdowns.resetDamage(tostring(player.UserId))
		placeOnSpot(player, character)
	end)
	if player.Character ~= nil then
		task.spawn(placeOnSpot, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	spots.release(player.UserId)
	knockdowns.resetDamage(tostring(player.UserId))
end)

WaterWatch.start(arena.waterTop, function(player: Player)
	Log.info("Match", `{player.Name} touched the water and is out`)
	spots.release(player.UserId)
end)

if RunService:IsStudio() and Config.dev.practiceDummy then
	local middle = Config.arena.center
	PracticeDummy.start({
		position = middle,
		facing = middle + Vector3.new(1, 0, 0),
		floor = arena.platformTop,
		waterTop = arena.waterTop,
		tag = PunchService.punchableTag,
		onSpawned = function()
			knockdowns.resetDamage(PracticeDummy.bodyId)
		end,
	})
end

Log.info("Main", "Punch Them Off server started (stage 3: damage and knockback)")
