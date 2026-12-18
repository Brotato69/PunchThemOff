--!strict

-- Loads, changes and saves every player's data with ProfileStore (adapted from Bombastic).
--
-- Data is only ever used after it has loaded. If it cannot be loaded the player is told, and sent away a few seconds
-- later instead of playing on with empty data, which would later overwrite their real save. Only one server at a time
-- can have a player's data (a session lock), so nothing can be counted twice.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.PlayerDataApi)
local ProfileLoader = require(script.Parent.ProfileLoader)

type Profile = ProfileStore.Profile<PlayerProfile.Data>

-- (Defined in PlayerDataApi, so a service that only asks does not have to load the data library.)
export type PlayerData = PlayerDataApi.PlayerData

type View = {
	get: () -> PlayerProfile.View,
	set: (view: PlayerProfile.View) -> (),
}

local KICK_MESSAGE_LOAD_FAILED = "Your data could not be loaded. Please rejoin in a moment."
local KICK_MESSAGE_SESSION_ENDED = "Your data session ended. Please rejoin."
-- Starting a player's data session can fail for a moment (for example when they leave and rejoin very fast).
local LOAD_ATTEMPTS = 5
local LOAD_RETRY_SECONDS = 1.5
local LOAD_POLL_SECONDS = 0.1

local PlayerDataModule = {}

-- Starts looking after players' data. Returns the object the rest of the game uses.
function PlayerDataModule.start(): PlayerData
	local trove = Trove.new()

	-- Studio gets its own store, so test data never mixes with real players' data.
	local storeName = if RunService:IsStudio() then Config.data.studioStoreName else Config.data.storeName
	local store = ProfileStore.New(storeName, PlayerProfile.new())

	local profiles: { [Player]: Profile } = {}
	local views: { [Player]: View } = {}

	-- Tells the player's screen what their data looks like now.
	local function publish(player: Player)
		local profile, view = profiles[player], views[player]
		if profile ~= nil and view ~= nil then
			view.set(PlayerProfile.view(profile.Data))
		end
	end

	-- Tells the player's screen that their data is not available, gives them a few seconds to read it, and then sends
	-- them out. Playing on without saved data is not allowed, because it could overwrite their real save later.
	local function sendAway(player: Player, message: string)
		for _ = 1, Config.data.failedNoticeSeconds do
			if player.Parent ~= Players then
				return
			end
			-- Said every second, in case the player's screen was not ready to listen yet.
			Net.dataFailed:fire(player)
			task.wait(1)
		end
		if player.Parent == Players then
			player:Kick(message)
		end
	end

	local function load(player: Player)
		-- Every way this can fail is caught inside (see ProfileLoader): the player ends up with their data, or is told
		-- they have none. Never with nothing and no word.
		local profile = ProfileLoader.load({
			who = player.Name,
			start = function(): Profile?
				-- (ProfileStore describes its data type a little differently from ours, so it is named here once.)
				return store:StartSessionAsync(tostring(player.UserId), {
					Cancel = function()
						return player.Parent ~= Players
					end,
				}) :: any
			end,
			prepare = function(loaded: Profile)
				-- Tying the save to the player's id lets Roblox find and delete it if the player asks for that.
				loaded:AddUserId(player.UserId)
				PlayerProfile.repair(loaded.Data)
			end,
			release = function(loaded: Profile)
				loaded:EndSession()
			end,
			stillHere = function(): boolean
				return player.Parent == Players
			end,
			attempts = LOAD_ATTEMPTS,
			retrySeconds = LOAD_RETRY_SECONDS,
		})

		if profile == nil then
			-- Another server is holding this data, the game is shutting down, or Roblox's data service is failing.
			if player.Parent == Players then
				sendAway(player, KICK_MESSAGE_LOAD_FAILED)
			end
			return
		end

		profile.OnSessionEnd:Connect(function()
			profiles[player] = nil
			views[player] = nil
			if player.Parent == Players then
				task.spawn(sendAway, player, KICK_MESSAGE_SESSION_ENDED)
			end
		end)

		if player.Parent ~= Players then
			profile:EndSession()
			return
		end

		local get, set = Charm.signal(PlayerProfile.view(profile.Data))
		profiles[player] = profile
		views[player] = {
			get = get,
			set = function(view: PlayerProfile.View)
				set(view)
			end,
		}
		Log.info("Data", `Loaded {player.Name}'s data ({profile.Data.wins} wins)`)
	end

	trove:Connect(Players.PlayerAdded, function(player: Player)
		task.spawn(load, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		local profile = profiles[player]
		if profile ~= nil then
			profile:EndSession()
		end
	end)

	local function profileOf(userId: number): (Player?, Profile?)
		local player = Players:GetPlayerByUserId(userId)
		return player, if player ~= nil then profiles[player] else nil
	end

	local self = {} :: PlayerData

	function self.waitUntilLoaded(player: Player): boolean
		while profiles[player] == nil and player.Parent == Players do
			task.wait(LOAD_POLL_SECONDS)
		end
		return profiles[player] ~= nil
	end

	function self.viewGetter(player: Player): (() -> PlayerProfile.View)?
		local view = views[player]
		return if view ~= nil then view.get else nil
	end

	function self.tutorialDone(player: Player): boolean?
		local profile = profiles[player]
		return if profile ~= nil then profile.Data.tutorialDone else nil
	end

	function self.finishTutorial(player: Player): boolean
		local profile = profiles[player]
		if profile == nil or not PlayerProfile.finishTutorial(profile.Data) then
			return false
		end
		publish(player)
		-- Saved straight away, so leaving at once does not show the tutorial a second time.
		profile:Save()
		Log.info("Data", `{player.Name} is done with the tutorial`)
		return true
	end

	function self.recordMatch(userId: number, result: PlayerProfile.MatchResult): boolean
		local player, profile = profileOf(userId)
		if player == nil or profile == nil then
			return false
		end
		PlayerProfile.recordMatch(profile.Data, result)
		publish(player)
		local saved = profile.Data
		Log.info("Data", `{player.Name}: {saved.matchesPlayed} played, {saved.wins} won, {saved.knockOffs} knock-offs`)
		return true
	end

	function self.recordParkScore(player: Player, score: number): (number?, boolean)
		local profile = profiles[player]
		if profile == nil then
			return nil, false
		end
		local beaten = PlayerProfile.recordParkScore(profile.Data, score)
		if beaten then
			publish(player)
			Log.info("Data", `{player.Name} set a new Punch Park best: {profile.Data.parkBest}`)
		end
		return profile.Data.parkBest, beaten
	end

	function self.parkBest(player: Player): number?
		local profile = profiles[player]
		return if profile ~= nil then profile.Data.parkBest else nil
	end

	function self.setSetting(player: Player, setting: PlayerProfile.Setting, on: boolean): boolean
		local profile = profiles[player]
		if profile == nil or not PlayerProfile.setSetting(profile.Data, setting, on) then
			return false
		end
		publish(player)
		return true
	end

	function self.stop()
		trove:Destroy()
		for _, profile in profiles do
			profile:EndSession()
		end
	end

	return self
end

return PlayerDataModule
