--!strict

-- Starts the game on the server.
--
-- Stage 1 (arena): builds the arena and puts every player on a start spot. Touching the water puts a player out.
-- There is no lobby or match yet (stage 4), so for testing a player who is out comes back on a free start spot after
-- Config.testRespawnDelay seconds.
--
-- Stage 2 (glove): players punch; the server decides what each punch hits. Hits do nothing yet besides a flash (damage
-- and knockback come in stage 3). In Studio a practice dummy stands in the middle to punch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Arena = require(script.Parent.Arena.Arena)
local PracticeDummy = require(script.Parent.Arena.PracticeDummy)
local PunchService = require(script.Parent.Match.PunchService)
local SpotKeeper = require(script.Parent.Arena.SpotKeeper)
local WaterWatch = require(script.Parent.Match.WaterWatch)

-- The see-through copy of the arena for editing in Studio (scripts/preview.sh) makes way for the real one.
local preview = workspace:FindFirstChild("ArenaPreview")
if preview ~= nil then
	preview:Destroy()
end

local arena = Arena.build()
local spots = SpotKeeper.new(arena.spotCount)

Players.RespawnTime = Config.testRespawnDelay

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
end)

WaterWatch.start(arena.waterTop, function(player: Player)
	Log.info("Match", `{player.Name} touched the water and is out`)
	spots.release(player.UserId)
end)

PunchService.start({
	onHit = function(attacker: Player, victim: Model)
		Log.info("Punch", `{attacker.Name} punched {victim.Name}`)
	end,
})

if RunService:IsStudio() and Config.dev.practiceDummy then
	task.spawn(function()
		local middle = Config.arena.center
		PracticeDummy.spawn(middle, middle + Vector3.new(1, 0, 0), arena.platformTop, PunchService.punchableTag)
	end)
end

Log.info("Main", "Punch Them Off server started (stage 2: glove)")
