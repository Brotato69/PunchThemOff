--!strict

-- Tells every screen who went out of the match, for the knock-off feed (as in Bombastic's MatchService). The fighters'
-- names are remembered while the match runs, so a player who left still has a name in the feed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Feed = require(ReplicatedStorage.Shared.Game.Feed)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Net = require(ReplicatedStorage.Shared.Net)
local MatchListener = require(script.Parent.MatchListener)

local FeedService = {}

-- `nameOf` gives the name of a fighter who is still in the game, or nil.
function FeedService.new(nameOf: (userId: number) -> string?): MatchListener.Listener
	local names: { [number]: string } = {}

	local function nameFor(userId: number): string
		local known = names[userId] or nameOf(userId)
		return known or "Someone"
	end

	return {
		onStateChanged = function(state: MatchMachine.State, previous: MatchMachine.State)
			if #state.fighters == 0 then
				-- Back in the lobby: the next match starts with fresh names.
				table.clear(names)
				return
			end
			for _, userId in state.fighters do
				local name = if names[userId] == nil then nameOf(userId) else nil
				if name ~= nil then
					names[userId] = name
				end
			end
			for _, event in Feed.newEvents(previous.removed, state.removed, nameFor) do
				Net.feed:fireAll(event)
			end
		end,
	}
end

return FeedService
