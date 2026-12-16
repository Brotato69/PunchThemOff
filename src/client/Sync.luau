--!strict

-- Connects this player's copy of the fight state to the server (as in Bombastic). The server only ever sends updates;
-- nothing here can change the real state.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharmSync = require(ReplicatedStorage.Packages.CharmSync)
local FightState = require(ReplicatedStorage.Shared.Game.FightState)
local Net = require(ReplicatedStorage.Shared.Net)

local Sync = {}

function Sync.start(fight: FightState.FightState)
	CharmSync.client.addSignals({
		[FightState.damagesKey] = fight.setDamages,
	})

	Net.sync:connect(function(payloads)
		CharmSync.client.patch(payloads)
	end)

	-- Only now that we are listening, ask the server to start sending.
	Net.ready:fire()
end

return Sync
