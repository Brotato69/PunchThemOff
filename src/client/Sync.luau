--!strict

-- Connects this player's copies of the shared state to the server (as in Bombastic): the match, their own saved data
-- and their AFK switch. The server only ever sends updates; nothing here can change the real state.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AfkSwitch = require(ReplicatedStorage.Shared.Game.AfkSwitch)
local Charm = require(ReplicatedStorage.Packages.Charm)
local CharmSync = require(ReplicatedStorage.Packages.CharmSync)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)

local Sync = {}

-- What only this player gets to see.
export type Personal = {
	-- Their own saved data, or nil until it has loaded.
	profile: () -> PlayerProfile.View?,
	-- Whether they are AFK, as the server sees it.
	afk: () -> boolean,
}

function Sync.start(store: MatchStore.MatchStore): Personal
	local userId = Players.LocalPlayer.UserId
	local getProfile, setProfile = Charm.signal(nil :: PlayerProfile.View?)
	local getAfk, setAfk = Charm.signal(false)
	local setters: { [string]: (any) -> any } = table.clone(store.setters)
	setters[PlayerProfile.syncKey(userId)] = setProfile
	setters[AfkSwitch.key(userId)] = setAfk
	CharmSync.client.addSignals(setters)
	Net.sync:connect(function(payloads)
		CharmSync.client.patch(payloads)
	end)
	-- Only now that we are listening, ask the server to start sending.
	Net.ready:fire()
	return { profile = getProfile, afk = getAfk }
end

return Sync
