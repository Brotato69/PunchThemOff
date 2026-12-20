--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local MatchMachine = require(script.Parent.MatchMachine)
local Phase = require(script.Parent.Phase)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local TIMINGS: MatchMachine.Timings = {
	minPlayers = 2,
	maxPlayers = 8,
	lobbyCountdown = 3,
	introSeconds = 3,
	winnerShownFor = 2,
}

local function ticks(state: MatchMachine.State, count: number, eligible: { number }): MatchMachine.State
	for _ = 1, count do
		state = MatchMachine.tick(state, TIMINGS, eligible)
	end
	return state
end

-- A match with these fighters, fighting.
local function fighting(userIds: { number }): MatchMachine.State
	local state = ticks(MatchMachine.new(), 1, userIds)
	state = ticks(state, TIMINGS.lobbyCountdown, userIds)
	expect(state.phase).toBe(Phase.Intro)
	state = ticks(state, TIMINGS.introSeconds, userIds)
	expect(state.phase).toBe(Phase.Fight)
	return state
end

describe("MatchMachine before a match", function()
	it("waits while fewer than two players are ready", function()
		local state = ticks(MatchMachine.new(), 5, { 1 })
		expect(state.phase).toBe(Phase.Waiting)
	end)

	it("counts down once two players are ready, then starts the match with them", function()
		local state = ticks(MatchMachine.new(), 1, { 1, 2 })
		expect(state.phase).toBe(Phase.LobbyCountdown)
		expect(state.secondsLeft).toBe(3)
		state = ticks(state, 2, { 1, 2 })
		expect(state.secondsLeft).toBe(1)
		state = ticks(state, 1, { 1, 2, 3 })
		expect(state.phase).toBe(Phase.Intro)
		expect(state.fighters).toEqual({ 1, 2, 3 })
		expect(state.alive).toEqual({ 1, 2, 3 })
	end)

	it("goes back to waiting when too few players are left to start", function()
		local state = ticks(MatchMachine.new(), 2, { 1, 2 })
		state = ticks(state, 1, { 1 })
		expect(state.phase).toBe(Phase.Waiting)
	end)

	it("takes at most the most players a match holds, in the order given", function()
		local many = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }
		local state = ticks(MatchMachine.new(), 1 + TIMINGS.lobbyCountdown, many)
		expect(state.fighters).toEqual({ 1, 2, 3, 4, 5, 6, 7, 8 })
	end)
end)

describe("MatchMachine during a match", function()
	it("shows 3-2-1 and then fights, with no clock", function()
		local state = ticks(MatchMachine.new(), 1 + TIMINGS.lobbyCountdown, { 1, 2 })
		expect(state.phase).toBe(Phase.Intro)
		expect(state.secondsLeft).toBe(3)
		state = ticks(state, 2, {})
		expect(state.secondsLeft).toBe(1)
		state = ticks(state, 1, {})
		expect(state.phase).toBe(Phase.Fight)
		state = ticks(state, 100, {})
		expect(state.phase).toBe(Phase.Fight)
	end)

	it("makes the last one standing the winner", function()
		local state = fighting({ 1, 2, 3 })
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", 1, 10)
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 11)
		expect(state.phase).toBe(Phase.Fight)
		state = ticks(state, 1, {})
		expect(state.phase).toBe(Phase.Winner)
		expect(state.winner).toBe(1)
	end)

	it("lets the later of the final two to touch the water win when they fall in the same second", function()
		local state = fighting({ 1, 2 })
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10.2)
		state = MatchMachine.playerRemoved(state, 1, "Eliminated", nil, 10.6)
		state = ticks(state, 1, {})
		expect(state.winner).toBe(1)
	end)

	it("is a draw, with no winner, when the last ones touch the water at exactly the same moment", function()
		local state = fighting({ 1, 2, 3 })
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 9)
		state = MatchMachine.playerRemoved(state, 1, "Eliminated", nil, 10)
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10)
		state = ticks(state, 1, {})
		expect(state.phase).toBe(Phase.Winner)
		expect(state.winner).toBeNil()
		expect(state.drawn).toEqual({ 1, 2 })
	end)

	it("only draws the players who went out at the very last moment", function()
		local state = fighting({ 1, 2, 3, 4 })
		state = MatchMachine.playerRemoved(state, 4, "Eliminated", nil, 10)
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 10.5)
		state = MatchMachine.playerRemoved(state, 1, "Eliminated", nil, 10.5)
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10.5)
		state = ticks(state, 1, {})
		expect(state.drawn).toEqual({ 3, 1, 2 })
		expect(MatchMachine.placements(state)).toEqual({ 2, 1, 3, 4 })
	end)

	it("is no draw when one player is left standing", function()
		local state = fighting({ 1, 2, 3 })
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10)
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 10)
		state = ticks(state, 1, {})
		expect(state.winner).toBe(1)
		expect(state.drawn).toEqual({})
	end)

	it("forgets the draw when the next match starts", function()
		local state = fighting({ 1, 2 })
		state = MatchMachine.playerRemoved(state, 1, "Eliminated", nil, 10)
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10)
		state = ticks(state, 1 + TIMINGS.winnerShownFor, { 1, 2 })
		expect(state.phase).toBe(Phase.Waiting)
		expect(state.drawn).toEqual({})
	end)

	it("has no winner when the last one left the server", function()
		local state = fighting({ 1, 2 })
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10)
		state = MatchMachine.playerRemoved(state, 1, "Left", nil, 10.5)
		state = ticks(state, 1, {})
		expect(state.phase).toBe(Phase.Winner)
		expect(state.winner).toBeNil()
	end)

	it("ends the match when everyone else leaves during the 3-2-1", function()
		local state = ticks(MatchMachine.new(), 1 + TIMINGS.lobbyCountdown, { 1, 2 })
		state = MatchMachine.playerRemoved(state, 2, "Left", nil, 5)
		state = ticks(state, 1, {})
		expect(state.phase).toBe(Phase.Winner)
		expect(state.winner).toBe(1)
	end)

	it("never credits players for knocking themselves off, and gives no credit for leaving", function()
		local state = fighting({ 1, 2, 3 })
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", 2, 10)
		state = MatchMachine.playerRemoved(state, 3, "Left", 1, 11)
		expect(state.removed[1].by).toBeNil()
		expect(state.removed[2].by).toBeNil()
	end)

	it("ignores players who are not in the match, and anything outside a match", function()
		local waiting = MatchMachine.new()
		expect(MatchMachine.playerRemoved(waiting, 1, "Eliminated", nil, 1)).toBe(waiting)
		local state = fighting({ 1, 2 })
		expect(MatchMachine.playerRemoved(state, 7, "Eliminated", nil, 1)).toBe(state)
	end)

	it("shows the winner for a moment, then goes back to the lobby", function()
		local state = fighting({ 1, 2 })
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 10)
		state = ticks(state, 1, {})
		expect(state.secondsLeft).toBe(2)
		state = ticks(state, 2, { 1, 2 })
		expect(state.phase).toBe(Phase.Waiting)
		expect(state.fighters).toEqual({})
	end)
end)

describe("MatchMachine.placements", function()
	it("puts the winner first, then the others from the last one out to the first", function()
		local state = fighting({ 1, 2, 3, 4 })
		state = MatchMachine.playerRemoved(state, 4, "Eliminated", nil, 1)
		state = MatchMachine.playerRemoved(state, 2, "Left", nil, 2)
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 3)
		state = ticks(state, 1, {})
		expect(MatchMachine.placements(state)).toEqual({ 1, 3, 2, 4 })
	end)
end)

describe("MatchMachine.placeOf", function()
	-- Each player's place, as "1", or "1 drew" for players who drew, or "none".
	local function places(state: MatchMachine.State, userIds: { number }): { string }
		local found: { string } = {}
		for _, userId in userIds do
			local place, drew = MatchMachine.placeOf(state, userId)
			table.insert(found, if place == nil then "none" elseif drew then `{place} drew` else tostring(place))
		end
		return found
	end

	it("gives the winner 1st and the others their place from the last one out to the first", function()
		local state = fighting({ 1, 2, 3, 4 })
		state = MatchMachine.playerRemoved(state, 4, "Eliminated", nil, 1)
		state = MatchMachine.playerRemoved(state, 2, "Left", nil, 2)
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 3)
		state = ticks(state, 1, {})
		expect(places(state, { 1, 3, 2, 4 })).toEqual({ "1", "2", "3", "4" })
	end)

	it("lets the later of the final two to go out win, and gives the other 2nd", function()
		local state = fighting({ 1, 2, 3 })
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 1)
		state = MatchMachine.playerRemoved(state, 1, "Eliminated", nil, 5.2)
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 5.4)
		state = ticks(state, 1, {})
		expect(state.winner).toBe(2)
		expect(places(state, { 2, 1, 3 })).toEqual({ "1", "2", "3" })
	end)

	it("lets players who went out at exactly the same moment share the better place", function()
		local state = fighting({ 1, 2, 3, 4 })
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 2)
		state = MatchMachine.playerRemoved(state, 4, "Eliminated", nil, 2)
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 6)
		state = ticks(state, 1, {})
		expect(places(state, { 1, 2, 3, 4 })).toEqual({ "1", "2", "3", "3" })
	end)

	it("marks the players who drew, and puts the next one out right after them", function()
		local state = fighting({ 1, 2, 3, 4 })
		state = MatchMachine.playerRemoved(state, 4, "Eliminated", nil, 1)
		state = MatchMachine.playerRemoved(state, 3, "Eliminated", nil, 4)
		state = MatchMachine.playerRemoved(state, 1, "Eliminated", nil, 9)
		state = MatchMachine.playerRemoved(state, 2, "Eliminated", nil, 9)
		state = ticks(state, 1, {})
		expect(state.drawn).toEqual({ 1, 2 })
		expect(places(state, { 1, 2, 3, 4 })).toEqual({ "1 drew", "1 drew", "3", "4" })
	end)

	it("places a fighter who leaves mid-match below everyone still in it", function()
		local state = fighting({ 1, 2, 3, 4 })
		state = MatchMachine.playerRemoved(state, 4, "Eliminated", nil, 1)
		-- Still standing, as the game is told they are leaving.
		expect(places(state, { 2 })).toEqual({ "3" })
		-- Once they are out, the same place.
		state = MatchMachine.playerRemoved(state, 2, "Left", nil, 3)
		expect(places(state, { 2, 4 })).toEqual({ "3", "4" })
	end)

	it("knows no place for a player who is not in the match", function()
		local state = fighting({ 1, 2 })
		expect(places(state, { 7 })).toEqual({ "none" })
	end)
end)
