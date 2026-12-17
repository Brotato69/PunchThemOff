--!strict

-- The rules of how a match moves from phase to phase (adapted from Bombastic). It only does arithmetic on a plain state
-- value (no Roblox objects, no waiting), so every rule can be tested exactly. The server calls `tick` once per second,
-- and `playerRemoved` when a fighter falls in the water, resets or leaves.
--
-- Players who go out in the same second are judged together on the next tick: the one who went out last places higher,
-- so of the final two, the last to touch the water wins. Two who touch it at exactly the same moment are drawn by lot.
local Phase = require(script.Parent.Phase)

type Phase = Phase.Phase

export type Timings = {
	minPlayers: number,
	maxPlayers: number,
	lobbyCountdown: number,
	introSeconds: number,
	winnerShownFor: number,
}

export type RemovalReason = "Left" | "Eliminated"

export type Removal = {
	userId: number,
	reason: RemovalReason,
	-- The player who gets the credit for knocking this one off, if any. Never the player themselves.
	by: number?,
	-- When it happened. Players who went out at exactly the same moment have exactly the same time.
	at: number,
}

export type State = {
	phase: Phase,
	-- Seconds left in the current phase. 0 when the phase has no end time (waiting, fighting).
	secondsLeft: number,
	-- Everyone who started the current match, and who of them is still in it.
	fighters: { number },
	alive: { number },
	-- Everyone who is out of this match, in the order it happened. Placements come from this list.
	removed: { Removal },
	-- Who won. Only set during the Winner phase, and nil if nobody won.
	winner: number?,
}

-- Picks one of several players who went out at exactly the same moment. The game draws by lot; tests pass their own.
export type Pick = (userIds: { number }) -> number

local MatchMachine = {}

function MatchMachine.new(): State
	return {
		phase = Phase.Waiting,
		secondsLeft = 0,
		fighters = {},
		alive = {},
		removed = {},
		winner = nil,
	}
end

local function enter(state: State, phase: Phase, seconds: number): State
	local nextState = table.clone(state)
	nextState.phase = phase
	nextState.secondsLeft = seconds
	return nextState
end

local randomPick: Pick = function(userIds: { number }): number
	return userIds[math.random(1, #userIds)]
end

-- With one player left, that player wins. If the last players went out in the same second, the one who went out last
-- wins, and of several who went out at exactly that moment one is drawn. If the last one left the server, nobody wins.
local function findWinner(state: State, pick: Pick): number?
	if #state.alive == 1 then
		return state.alive[1]
	end
	if #state.alive > 1 then
		return nil
	end
	local last = state.removed[#state.removed]
	if last == nil or last.reason ~= "Eliminated" then
		return nil
	end
	local tied: { number } = {}
	for index = #state.removed, 1, -1 do
		local removal = state.removed[index]
		if removal.at ~= last.at or removal.reason ~= "Eliminated" then
			break
		end
		table.insert(tied, removal.userId)
	end
	return if #tied == 1 then tied[1] else pick(tied)
end

local function startMatch(state: State, timings: Timings, eligible: { number }): State
	local fighters: { number } = {}
	for index = 1, math.min(#eligible, timings.maxPlayers) do
		table.insert(fighters, eligible[index])
	end
	local nextState = enter(state, Phase.Intro, timings.introSeconds)
	nextState.fighters = fighters
	nextState.alive = table.clone(fighters)
	nextState.removed = {}
	nextState.winner = nil
	return nextState
end

-- One second has passed. `eligible` lists the players who could join a match right now (loaded in, with a living
-- character, and not AFK), in the order they should get a place. It is only used before a match starts.
function MatchMachine.tick(state: State, timings: Timings, eligible: { number }, pick: Pick?): State
	local phase = state.phase

	if phase == Phase.Waiting then
		if #eligible >= timings.minPlayers then
			return enter(state, Phase.LobbyCountdown, timings.lobbyCountdown)
		end
		return state
	end

	if phase == Phase.LobbyCountdown then
		-- Too many players left or went AFK: wait again instead of starting a match nobody can play.
		if #eligible < timings.minPlayers then
			return MatchMachine.new()
		end
		if state.secondsLeft <= 1 then
			return startMatch(state, timings, eligible)
		end
		return enter(state, Phase.LobbyCountdown, state.secondsLeft - 1)
	end

	if Phase.isMatchPhase(state.phase) and #state.alive <= 1 then
		local nextState = enter(state, Phase.Winner, timings.winnerShownFor)
		nextState.winner = findWinner(state, pick or randomPick)
		return nextState
	end

	if phase == Phase.Intro then
		if state.secondsLeft <= 1 then
			return enter(state, Phase.Fight, 0)
		end
		return enter(state, Phase.Intro, state.secondsLeft - 1)
	end

	if phase == Phase.Winner then
		if state.secondsLeft <= 1 then
			-- Everyone goes back to the lobby, and the next countdown starts as soon as enough players are ready.
			return MatchMachine.new()
		end
		return enter(state, Phase.Winner, state.secondsLeft - 1)
	end

	-- Fighting has no clock: it lasts until one player is left (the falling tiles make sure that happens).
	return state
end

-- A fighter fell in the water, reset or left. Ignored when no match is running or the player is not in it. `by` is the
-- player who gets the credit for the knock-off, if any; `at` is when it happened.
function MatchMachine.playerRemoved(state: State, userId: number, reason: RemovalReason, by: number?, at: number): State
	if not Phase.isMatchPhase(state.phase) then
		return state
	end
	local index = table.find(state.alive, userId)
	if index == nil then
		return state
	end
	local alive = table.clone(state.alive)
	table.remove(alive, index)
	local removed = table.clone(state.removed)
	table.insert(removed, {
		userId = userId,
		reason = reason,
		by = if reason == "Eliminated" and by ~= userId then by else nil,
		at = at,
	})
	local nextState = table.clone(state)
	nextState.alive = alive
	nextState.removed = removed
	return nextState
end

-- Everyone who fought in the match, best first: the winner, then the others from the last one out to the first.
function MatchMachine.placements(state: State): { number }
	local order: { number } = {}
	if state.winner ~= nil then
		table.insert(order, state.winner)
	end
	for _, userId in state.alive do
		if userId ~= state.winner then
			table.insert(order, userId)
		end
	end
	for index = #state.removed, 1, -1 do
		local userId = state.removed[index].userId
		if userId ~= state.winner then
			table.insert(order, userId)
		end
	end
	return order
end

return MatchMachine
