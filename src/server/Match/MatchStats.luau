--!strict

-- Counts every finished match in each player's saved data: one more match played, a win for the winner, and the
-- players each fighter knocked off. (The coin and XP payout comes in stage 7.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local Fighters = require(script.Parent.Fighters)
local MatchListener = require(script.Parent.MatchListener)

local MatchStats = {}

function MatchStats.new(data: PlayerDataApi.PlayerData, fighters: Fighters.Fighters): MatchListener.Listener
	local function onStateChanged(state: MatchMachine.State, previous: MatchMachine.State)
		if state.phase ~= Phase.Winner or previous.phase == Phase.Winner then
			return
		end
		local knockOffs: { [number]: number } = {}
		for _, removal in state.removed do
			local by = removal.by
			if by ~= nil then
				knockOffs[by] = (knockOffs[by] or 0) + 1
			end
		end
		for _, userId in state.fighters do
			if not fighters.isTestFighter(userId) then
				data.recordMatch(userId, { won = state.winner == userId, knockOffs = knockOffs[userId] or 0 })
			end
		end
	end

	return { onStateChanged = onStateChanged }
end

return MatchStats
