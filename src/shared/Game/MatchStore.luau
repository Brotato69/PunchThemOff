--!strict

-- The match state every player's screen gets to see (as in Bombastic's MatchStore): the phase and its countdown, who
-- is fighting, the winner's name, and everyone's damage. The server fills it in and Charm Sync copies it to the screens
-- (see the server's and the client's Sync). Secrets must never be put in here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Damages = require(script.Parent.Damages)
local Phase = require(script.Parent.Phase)

export type Snapshot = {
	phase: Phase.Phase,
	-- Seconds left in the phase (the lobby countdown, the 3-2-1, the winner's name).
	secondsLeft: number,
	-- Ids (as text, see Damages.bodyId) of everyone in the current match, and of those still in it.
	fighters: { [string]: boolean },
	alive: { [string]: boolean },
	-- Players ready for the next match: in the lobby, loaded in and not AFK.
	waitingCount: number,
	-- The winner's name while it shows ("" when nobody won).
	winnerName: string,
	-- Whether the match that just ended is a draw (the last ones touched the water at exactly the same moment).
	draw: boolean,
}

export type MatchStore = {
	phase: () -> Phase.Phase,
	secondsLeft: () -> number,
	fighters: () -> { [string]: boolean },
	alive: () -> { [string]: boolean },
	waitingCount: () -> number,
	winnerName: () -> string,
	draw: () -> boolean,
	-- Damage percentage of every body that has some, keyed by body id. A body that is not listed has 0%.
	damages: () -> Damages.List,
	setDamages: (damages: Damages.List) -> (),
	-- Sets everything except the damages at once.
	apply: (snapshot: Snapshot) -> (),
	-- The pieces of state under the names they are sent with: getters for the server's Sync, setters for the screens'.
	getters: { [string]: () -> any },
	setters: { [string]: (any) -> any },
}

local MatchStore = {}

function MatchStore.new(): MatchStore
	-- Charm widens a phase to plain text, so the phase signal is given its exact type afterwards.
	local getPhaseText, setPhaseText = Charm.signal(Phase.Waiting :: string)
	local getPhase = getPhaseText :: () -> Phase.Phase
	local getSecondsLeft, setSecondsLeft = Charm.signal(0)
	local getFighters, setFighters = Charm.signal({} :: { [string]: boolean })
	local getAlive, setAlive = Charm.signal({} :: { [string]: boolean })
	local getWaitingCount, setWaitingCount = Charm.signal(0)
	local getWinnerName, setWinnerName = Charm.signal("")
	local getDraw, setDraw = Charm.signal(false)
	local getDamages, setDamages = Charm.signal({} :: Damages.List)

	return {
		phase = getPhase,
		secondsLeft = getSecondsLeft,
		fighters = getFighters,
		alive = getAlive,
		waitingCount = getWaitingCount,
		winnerName = getWinnerName,
		draw = getDraw,
		damages = getDamages,
		setDamages = function(damages: Damages.List)
			setDamages(damages)
		end,
		apply = function(snapshot: Snapshot)
			Charm.batch(function()
				setPhaseText(snapshot.phase)
				setSecondsLeft(snapshot.secondsLeft)
				setFighters(snapshot.fighters)
				setAlive(snapshot.alive)
				setWaitingCount(snapshot.waitingCount)
				setWinnerName(snapshot.winnerName)
				setDraw(snapshot.draw)
			end)
		end,
		getters = {
			phase = getPhaseText,
			secondsLeft = getSecondsLeft,
			fighters = getFighters,
			alive = getAlive,
			waitingCount = getWaitingCount,
			winnerName = getWinnerName,
			draw = getDraw,
			damages = getDamages,
		},
		setters = {
			phase = setPhaseText,
			secondsLeft = setSecondsLeft,
			fighters = setFighters,
			alive = setAlive,
			waitingCount = setWaitingCount,
			winnerName = setWinnerName,
			draw = setDraw,
			damages = setDamages,
		},
	}
end

return MatchStore
