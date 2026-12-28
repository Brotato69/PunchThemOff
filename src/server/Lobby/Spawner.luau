--!strict

-- Gives players their characters. The server loads every character itself, and only once the player's device has
-- really arrived: it has loaded the game and finished any pre-roll ad on mobile (Player.Presence is Connected). Until
-- then the player has no character, so nothing can happen to them while they cannot play yet.
--
-- A player always appears in the lobby, on the pad (a new player is then taken to their own dummy for the tutorial, see
-- TrainingDummy). A player who dies in the lobby (or resets) is back a moment later. A fighter who is out of the running
-- match watches the rest of it instead, and everyone comes back to the lobby when it ends (MatchFlow asks for that).
--
-- Roblox sometimes fails to make a character. Then it is asked again, a little later each time, until the player has
-- one: nobody is ever left behind without a character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Climbing = require(ReplicatedStorage.Shared.Character.Climbing)
local Log = require(ReplicatedStorage.Shared.Log)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)

export type Options = {
	-- Whether a player stays without a character for now (they are out of the running match, and watching it).
	keepsWatching: (userId: number) -> boolean,
	-- How long after dying in the lobby a player comes back, in seconds.
	respawnSeconds: number,
	-- How long to wait before asking again when a character could not be made (see Config.lobby.respawnRetrySeconds).
	retrySeconds: { number },
	-- Told about every new character (to watch it).
	onCharacter: (player: Player, character: Model) -> (),
	-- Told when a player has a new character standing in the lobby. It may take its time (to wait for their data): nothing
	-- waits for it.
	onLobbyReady: (player: Player, character: Model) -> (),
}

export type Spawner = {
	-- Whether the player's device has loaded the game, and no new character is on its way to them. Only then can they
	-- join a match.
	hasArrived: (player: Player) -> boolean,
	-- Gives the player a fresh character in the lobby (unless one is already on its way).
	toLobby: (player: Player) -> (),
	stop: () -> (),
}

local Spawner = {}

-- Calls `callback` once the player's device has loaded the game, or right away if it already has.
local function whenArrived(player: Player, callback: () -> ()): RBXScriptConnection?
	if player.Presence == Enum.PlayerPresence.Connected then
		callback()
		return nil
	end
	local connection: RBXScriptConnection
	connection = player:GetPropertyChangedSignal("Presence"):Connect(function()
		if player.Presence == Enum.PlayerPresence.Connected then
			connection:Disconnect()
			callback()
		end
	end)
	return connection
end

function Spawner.start(options: Options): Spawner
	-- Roblox would otherwise give every player a character as soon as they join, and again a few seconds after every
	-- death, wherever they are.
	Players.CharacterAutoLoads = false

	local trove = Trove.new()
	local arrived: { [Player]: boolean } = {}
	-- Players whose new character is being made right now (or tried again in a moment). Never two at once.
	local loading: { [Player]: boolean } = {}

	local function toLobby(player: Player)
		if loading[player] or player.Parent ~= Players then
			return
		end
		loading[player] = true
		local old = player.Character
		task.spawn(function()
			local tries = 0
			Safely.persist("Spawn", options.retrySeconds, function(): boolean
				-- Until they have a living character that is not the one they had.
				local new = player.Character
				return player.Parent == Players and (new == old or Bodies.living(new) == nil)
			end, function()
				tries += 1
				player:LoadCharacterAsync()
			end)
			loading[player] = nil
			if tries > 1 then
				Log.info("Spawn", `{player.Name} needed {tries} tries to get a character`)
			end
			local character = player.Character
			if player.Parent == Players and character ~= nil then
				Safely.run("Spawn", function()
					options.onLobbyReady(player, character)
				end)
			end
		end)
	end

	local function watchCharacter(player: Player, character: Model)
		options.onCharacter(player, character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid == nil or not humanoid:IsA("Humanoid") then
			return
		end
		Climbing.switchOff(humanoid)
		humanoid.Died:Connect(function()
			task.delay(options.respawnSeconds, function()
				-- Only if nothing gave them a new character meanwhile, and they are not watching the running match.
				if
					player.Parent == Players
					and player.Character == character
					and not options.keepsWatching(player.UserId)
				then
					toLobby(player)
				end
			end)
		end)
	end

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			task.spawn(watchCharacter, player, character)
		end)
		local waiting = whenArrived(player, function()
			arrived[player] = true
			Log.info("Spawn", `{player.Name} has arrived`)
			toLobby(player)
		end)
		if waiting ~= nil then
			trove:Add(waiting)
		end
	end

	trove:Connect(Players.PlayerAdded, onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		arrived[player] = nil
		loading[player] = nil
	end)

	return {
		hasArrived = function(player: Player): boolean
			return arrived[player] == true and loading[player] == nil
		end,
		toLobby = toLobby,
		stop = function()
			trove:Destroy()
		end,
	}
end

return Spawner
