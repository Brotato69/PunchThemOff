--!strict

-- What a part of the game must offer to be told about the match (as in Bombastic). It has its own tiny file, so a
-- service that only follows the match does not have to load the whole match loop (MatchService) to name this type.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)

export type Listener = {
	-- Called whenever the match state changes. `previous` is the state just before.
	onStateChanged: (state: MatchMachine.State, previous: MatchMachine.State) -> (),
}

return {}
