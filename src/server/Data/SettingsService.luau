--!strict

-- Remembers the switches each player sets in their settings window (screen shake, music, sound effects) in their saved
-- data. The player's screen follows a switch by itself at once; the server only stores it, so the choice is still there
-- next time they play.
--
-- A screen's requests are stored at most once every MIN_SECONDS_BETWEEN_CHANGES. A request that comes sooner waits for
-- its turn instead of being dropped, so the saved switches always end up as the player left them, and a broken or
-- cheating screen cannot flood the server with changes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.PlayerDataApi)

local MIN_SECONDS_BETWEEN_CHANGES = 0.25

local SettingsService = {}

-- Starts listening. Returns a function that stops it.
function SettingsService.start(data: PlayerDataApi.PlayerData): () -> ()
	local trove = Trove.new()
	local lastStored: { [Player]: number } = {}
	-- The latest value of each switch a player asked for that is not stored yet, and whether storing it is planned.
	local waiting: { [Player]: { [string]: boolean } } = {}
	local planned: { [Player]: boolean } = {}

	local function store(player: Player)
		planned[player] = nil
		local changes = waiting[player]
		waiting[player] = nil
		if changes == nil or player.Parent == nil then
			return
		end
		lastStored[player] = os.clock()
		local function apply(setting: PlayerProfile.Setting)
			local on = changes[setting]
			if on ~= nil and data.setSetting(player, setting, on) then
				Log.info("Settings", `{player.Name} turned {setting} {if on then "on" else "off"}`)
			end
		end
		apply("ScreenShake")
		apply("Music")
		apply("SoundEffects")
	end

	-- (Remo has already checked that the switch is one of the three, and that `on` is true or false.)
	trove:Add(Net.setSetting:connect(function(player: Player, setting: PlayerProfile.Setting, on: boolean)
		local changes = waiting[player] or {}
		changes[setting] = on
		waiting[player] = changes
		if planned[player] then
			return
		end
		local wait = (lastStored[player] or -math.huge) + MIN_SECONDS_BETWEEN_CHANGES - os.clock()
		if wait <= 0 then
			store(player)
		else
			planned[player] = true
			task.delay(wait, store, player)
		end
	end))

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		lastStored[player] = nil
		waiting[player] = nil
		planned[player] = nil
	end)

	return function()
		trove:Destroy()
	end
end

return SettingsService
