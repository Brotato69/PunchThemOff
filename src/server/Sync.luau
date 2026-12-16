--!strict

-- (Taken from Bombastic.) Sends game state to players' screens. A screen asks for it once it is ready (`Net.ready`). Each "provider"
-- then says which pieces of state that player may see, and from then on only what changed is sent.
-- Things every player sees (the match) and things only one player sees (their own coins) both go through here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local CharmSync = require(ReplicatedStorage.Packages.CharmSync)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Returns the state one player should receive, keyed by name. May wait (for example for data to load).
-- Anything private to a player must have a key that contains that player's id.
export type Provider = (player: Player) -> { [string]: () -> any }?

export type Sync = {
	provide: (provider: Provider) -> (),
	stop: () -> (),
}

local Sync = {}

function Sync.start(): Sync
	local trove = Trove.new()
	local sync = CharmSync.server
	local providers: { Provider } = {}
	-- Players already sent their state. A screen only needs to ask once, and a cheater asking again and again would make
	-- the server do the same work over and over.
	local served: { [Player]: boolean } = {}

	trove:Add(Net.ready:connect(function(player: Player)
		if served[player] then
			return
		end
		served[player] = true

		for _, provider in providers do
			task.spawn(function()
				local signals = provider(player)
				if signals ~= nil and player.Parent == Players then
					sync.addSignalsToClient(player, signals)
				end
			end)
		end
	end))

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		served[player] = nil
		sync.removeClient(player)
	end)

	sync.connect(function(player, payloads)
		Net.sync:fire(player, payloads)
	end)

	return {
		provide = function(provider: Provider)
			table.insert(providers, provider)
		end,
		stop = function()
			sync.reset()
			trove:Destroy()
		end,
	}
end

return Sync
