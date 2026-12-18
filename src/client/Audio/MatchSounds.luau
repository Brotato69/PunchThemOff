--!strict

-- The sounds of the match itself, for this player alone: a tick on every number of the 3-2-1 and the whistle at "GO!"
-- (only for the players in the fight, who see the countdown), and the winner's tune for everyone when a winner's name
-- shows (not after a draw, or when nobody won).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Sfx = require(script.Parent.Sfx)

local MatchSounds = {}

function MatchSounds.start(store: MatchStore.MatchStore, role: () -> Role.Role)
	-- The number of the 3-2-1 that last ticked, so each number ticks once.
	local lastTick = 0

	local function onChange()
		local phase = store.phase()
		local fighting = role() == Role.Fighting
		if phase == Phase.Intro then
			local number = math.max(store.secondsLeft(), 1)
			if fighting and number ~= lastTick then
				lastTick = number
				Sfx.play("Tick")
			end
			return
		end
		lastTick = 0
	end
	Charm.subscribe(store.phase, onChange)
	Charm.subscribe(store.secondsLeft, onChange)

	-- (Charm hands the phases over as plain text.)
	Charm.subscribe(store.phase, function(phase: string, previous: string)
		if phase == Phase.Fight and previous ~= Phase.Fight and role() == Role.Fighting then
			Sfx.play("Go")
		elseif phase == Phase.Winner and previous ~= Phase.Winner then
			-- The winner's name and the draw arrive together with the phase (one update).
			if not store.draw() and store.winnerName() ~= "" then
				Sfx.play("Win")
			end
		end
	end)
end

return MatchSounds
