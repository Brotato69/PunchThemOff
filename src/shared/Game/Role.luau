--!strict

-- What a player is doing right now, as far as their screen is concerned (Bombastic's Presence). It decides what they
-- see: fighters get the fight, players who were knocked out watch the rest of it, everyone else gets the lobby.
local Phase = require(script.Parent.Phase)

-- Fighting: on the platform in the running match (also the winner, while their name shows).
-- Out: knocked out of the running match, and watching the rest of it until everyone goes back to the lobby.
-- Sidelined: in the lobby while a match runs without them (joined late, AFK, or knocked out and went back).
-- Lobby: no match is running.
export type Role = "Fighting" | "Out" | "Sidelined" | "Lobby"

local Role = {
	Fighting = "Fighting" :: "Fighting",
	Out = "Out" :: "Out",
	Sidelined = "Sidelined" :: "Sidelined",
	Lobby = "Lobby" :: "Lobby",
}

-- `isAlive`: the player is still in the match. `wasInMatch`: they were in it when it started. `hasBody`: they have a
-- living character (a knocked-out player only has one again once they went back to the lobby).
function Role.of(phase: Phase.Phase, isAlive: boolean, wasInMatch: boolean, hasBody: boolean): Role
	if Phase.isMatchPhase(phase) or phase == Phase.Winner then
		if isAlive and wasInMatch then
			return Role.Fighting
		end
		return if wasInMatch and not hasBody then Role.Out else Role.Sidelined
	end
	return Role.Lobby
end

return Role
