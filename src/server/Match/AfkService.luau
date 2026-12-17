--!strict

-- Remembers which players are AFK (adapted from Bombastic). An AFK player sits out the next matches but stays in the
-- lobby. Players switch it themselves with the AFK button, and the server switches it on for players who do nothing in
-- a few matches in a row (see IdleService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AfkSwitch = require(ReplicatedStorage.Shared.Game.AfkSwitch)
local Net = require(ReplicatedStorage.Shared.Net)
local Trove = require(ReplicatedStorage.Packages.Trove)

export type AfkService = {
	isAfk: (userId: number) -> boolean,
	-- Switches a player to AFK (or back) from the server.
	setAfk: (userId: number, afk: boolean) -> (),
	-- The player's switch as their screen should see it.
	viewGetter: (player: Player) -> (() -> boolean)?,
	stop: () -> (),
}

-- A player's screen may change the switch at most this often, in seconds, so pressing the button over and over cannot
-- keep restarting the lobby countdown for everyone.
local MIN_SECONDS_BETWEEN_CHANGES = 0.5

local AfkService = {}

function AfkService.start(): AfkService
	local trove = Trove.new()
	local switches: { [Player]: AfkSwitch.AfkSwitch } = {}
	local lastChange: { [Player]: number } = {}

	local function track(player: Player)
		switches[player] = AfkSwitch.new(false)
	end
	trove:Connect(Players.PlayerAdded, track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		switches[player] = nil
		lastChange[player] = nil
	end)

	-- (Remo has already checked that this is a true or false.)
	trove:Add(Net.setAfk:connect(function(player: Player, afk: boolean)
		local switch = switches[player]
		local now = os.clock()
		if switch == nil or now - (lastChange[player] or -math.huge) < MIN_SECONDS_BETWEEN_CHANGES then
			return
		end
		lastChange[player] = now
		switch.setter(afk)
	end))

	local function switchOf(userId: number): AfkSwitch.AfkSwitch?
		local player = Players:GetPlayerByUserId(userId)
		return if player ~= nil then switches[player] else nil
	end

	return {
		isAfk = function(userId: number): boolean
			local switch = switchOf(userId)
			return switch ~= nil and switch.getter()
		end,
		setAfk = function(userId: number, afk: boolean)
			local switch = switchOf(userId)
			if switch ~= nil then
				switch.setter(afk)
			end
		end,
		viewGetter = function(player: Player): (() -> boolean)?
			local switch = switches[player]
			return if switch ~= nil then switch.getter else nil
		end,
		stop = function()
			trove:Destroy()
			table.clear(switches)
		end,
	}
end

return AfkService
