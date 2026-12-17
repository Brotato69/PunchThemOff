--!strict

-- Runs the match on the server (adapted from Bombastic): asks MatchMachine to move on once per second, tells it when
-- fighters go out or leave, and publishes the result to the MatchStore so every screen can follow along. The listeners
-- are told about every change, so the world can react to it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Eligibility = require(ReplicatedStorage.Shared.Game.Eligibility)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Fighters = require(script.Parent.Fighters)
local MatchListener = require(script.Parent.MatchListener)

local TICK_SECONDS = 1

export type Controller = {
	stop: () -> (),
	-- The match as it is right now.
	state: () -> MatchMachine.State,
	-- Whether this fighter is in the running match and still standing (during the 3-2-1 and the fight).
	isAlive: (userId: number) -> boolean,
	-- Whether this fighter was knocked out of the running match and is watching the rest of it, until everyone goes back
	-- to the lobby.
	isOut: (userId: number) -> boolean,
	-- Knocks a fighter out of the match. `by` is the player who gets the credit, if anyone, and `at` is when it happened
	-- (os.clock()), which decides who went out first.
	eliminate: (userId: number, by: number?, at: number) -> (),
}

local MatchService = {}

-- `isAfk` says whether a player sits out the next matches.
function MatchService.start(
	store: MatchStore.MatchStore,
	listeners: { MatchListener.Listener },
	fighters: Fighters.Fighters,
	isAfk: (userId: number) -> boolean,
	timings: MatchMachine.Timings
): Controller
	local trove = Trove.new()
	local state = MatchMachine.new()
	-- How many players are ready for the next match (what the lobby shows).
	local waitingCount = 0
	-- Names of everyone seen since the lobby, so the winner's name still shows if the winner just left.
	local names: { [number]: string } = {}

	local function publish()
		local fighterIds: { [string]: boolean } = {}
		for _, userId in state.fighters do
			fighterIds[tostring(userId)] = true
		end
		local aliveIds: { [string]: boolean } = {}
		for _, userId in state.alive do
			aliveIds[tostring(userId)] = true
		end
		local winner = state.winner
		store.apply({
			phase = state.phase,
			secondsLeft = state.secondsLeft,
			fighters = fighterIds,
			alive = aliveIds,
			waitingCount = waitingCount,
			winnerName = if state.phase == Phase.Winner and winner ~= nil then names[winner] or "" else "",
			draw = state.phase == Phase.Winner and #state.drawn > 0,
		})
	end

	local function hasLivingCharacter(character: Model?): boolean
		if character == nil or character.Parent == nil then
			return false
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") ~= nil
	end

	-- Everyone who could join a match right now, in the order they get a place.
	local function eligibleUserIds(): { number }
		if state.phase == Phase.Waiting then
			table.clear(names)
		end
		local candidates: { Eligibility.Candidate } = {}
		for _, entry in fighters.everyone() do
			names[entry.userId] = entry.name
			table.insert(candidates, {
				userId = entry.userId,
				arrived = entry.arrived,
				-- A test fighter gets its body when the match starts.
				hasLivingCharacter = entry.isTestFighter or hasLivingCharacter(entry.character),
				afk = isAfk(entry.userId),
				isDummy = entry.isTestFighter,
			})
		end
		return Eligibility.userIds(candidates, timings.maxPlayers)
	end

	local function nameOf(userId: number): string
		return names[userId] or `Player {userId}`
	end

	-- Writes what just happened to the Output window, so the match can be followed there while testing.
	local function logChange(previous: MatchMachine.State)
		for index = #previous.removed + 1, #state.removed do
			local removal = state.removed[index]
			local by = removal.by
			if removal.reason == "Left" then
				Log.info("Match", `{nameOf(removal.userId)} left the match`)
			elseif by ~= nil then
				Log.info("Match", `{nameOf(by)} knocked {nameOf(removal.userId)} off`)
			else
				Log.info("Match", `{nameOf(removal.userId)} is out`)
			end
		end
		if state.phase == previous.phase then
			return
		end
		if state.phase == Phase.LobbyCountdown then
			Log.info("Match", `Countdown started: {waitingCount} ready`)
		elseif state.phase == Phase.Intro then
			local fighterNames: { string } = {}
			for _, userId in state.fighters do
				table.insert(fighterNames, nameOf(userId))
			end
			Log.info("Match", `Match started: {table.concat(fighterNames, ", ")}`)
		elseif state.phase == Phase.Fight then
			Log.info("Match", "GO!")
		elseif state.phase == Phase.Winner then
			local winner = state.winner
			if winner ~= nil then
				Log.info("Match", `{nameOf(winner)} wins`)
			elseif #state.drawn > 0 then
				local drawnNames: { string } = {}
				for _, userId in state.drawn do
					table.insert(drawnNames, nameOf(userId))
				end
				Log.info("Match", `Draw: {table.concat(drawnNames, " and ")} touched the water at the same moment`)
			else
				Log.info("Match", "Nobody wins")
			end
		elseif previous.phase == Phase.Winner then
			Log.info("Match", "Everyone goes back to the lobby")
		else
			Log.info("Match", "Countdown stopped: not enough players ready")
		end
	end

	local function setState(nextState: MatchMachine.State)
		if nextState == state then
			return
		end
		local previous = state
		state = nextState
		Safely.run("Match", function()
			logChange(previous)
		end)
		-- Each step is guarded on its own: a failure while telling the screens must not stop the rest of the game from
		-- hearing that the phase changed, and one broken listener must not stop the others.
		Safely.run("Match", publish)
		for _, listener in listeners do
			Safely.run("Match", function()
				listener.onStateChanged(state, previous)
			end)
		end
	end

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		setState(MatchMachine.playerRemoved(state, player.UserId, "Left", nil, os.clock()))
	end)

	trove:Add(task.spawn(function()
		local nextTickAt = os.clock() + TICK_SECONDS
		while true do
			task.wait(math.max(0, nextTickAt - os.clock()))
			-- After a long hitch, carry on from now instead of firing a burst of catch-up ticks.
			nextTickAt = math.max(nextTickAt + TICK_SECONDS, os.clock())
			-- If one tick fails, it is logged and the next second's tick still happens. Without this, a single failure
			-- would stop the clock for good and freeze the match until the server closed.
			Safely.run("Match", function()
				local eligible = eligibleUserIds()
				local countChanged = #eligible ~= waitingCount
				waitingCount = #eligible
				local nextState = MatchMachine.tick(state, timings, eligible)
				if nextState ~= state then
					setState(nextState)
				elseif countChanged then
					publish()
				end
			end)
		end
	end))

	Safely.run("Match", publish)

	return {
		stop = function()
			trove:Destroy()
		end,
		state = function(): MatchMachine.State
			return state
		end,
		isAlive = function(userId: number): boolean
			return Phase.isMatchPhase(state.phase) and table.find(state.alive, userId) ~= nil
		end,
		isOut = function(userId: number): boolean
			local running = Phase.isMatchPhase(state.phase) or state.phase == Phase.Winner
			return running and table.find(state.fighters, userId) ~= nil and table.find(state.alive, userId) == nil
		end,
		eliminate = function(userId: number, by: number?, at: number)
			setState(MatchMachine.playerRemoved(state, userId, "Eliminated", by, at))
		end,
	}
end

return MatchService
