--!strict

-- The phases a match goes through, in the order they happen (adapted from Bombastic). Always use these names instead
-- of typing the text by hand, so a typo is caught by the checks.
--
-- Waiting: in the lobby, fewer than 2 players ready.  LobbyCountdown: the 15-second countdown.  Intro: fighters stand
-- on their start spots for the 3-2-1.  Fight: punching, until one player is left.  Winner: the winner's name shows.
export type Phase = "Waiting" | "LobbyCountdown" | "Intro" | "Fight" | "Winner"

-- How much control fighters have over their character. Locked: they cannot walk, jump or punch.
export type Movement = "Free" | "Locked"

local Phase = {
	all = { "Waiting", "LobbyCountdown", "Intro", "Fight", "Winner" } :: { Phase },
	Waiting = "Waiting" :: "Waiting",
	LobbyCountdown = "LobbyCountdown" :: "LobbyCountdown",
	Intro = "Intro" :: "Intro",
	Fight = "Fight" :: "Fight",
	Winner = "Winner" :: "Winner",
}

-- Phases where a match is running and fighters can still be knocked out.
function Phase.isMatchPhase(phase: Phase): boolean
	return phase == Phase.Intro or phase == Phase.Fight
end

-- Phases where everyone is in the lobby.
function Phase.isLobbyPhase(phase: Phase): boolean
	return phase == Phase.Waiting or phase == Phase.LobbyCountdown
end

-- Whether fighters can move and punch in this phase.
function Phase.movement(phase: Phase): Movement
	return if phase == Phase.Intro then "Locked" else "Free"
end

-- The server sets this attribute (true) on a fighter's character while it is locked for the 3-2-1, so the player's
-- screen does not start a punch it would refuse.
Phase.LOCKED_ATTRIBUTE = "Locked"

return Phase
