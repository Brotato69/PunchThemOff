--!strict

-- What the rest of the game may ask of a player's saved data (as in Bombastic). It has its own file, apart from the code
-- that does the saving (PlayerData), so a service that only needs to ask does not have to load the data library, and
-- can be tested with a stand-in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)

export type PlayerData = {
	-- Waits until the player's data has loaded. Returns false if the player left or it could not load.
	waitUntilLoaded: (player: Player) -> boolean,
	-- The player's own data as their screen should see it. Updates whenever the data changes. Nil until it has loaded.
	viewGetter: (player: Player) -> (() -> PlayerProfile.View)?,
	-- Whether the player has done the tutorial (punched the training dummy). Nil if their data is not loaded.
	tutorialDone: (player: Player) -> boolean?,
	-- The player punched the training dummy. Saves it the first time; returns whether it was the first time.
	finishTutorial: (player: Player) -> boolean,
	-- Counts a finished match for a player. Returns false if their data is not loaded.
	recordMatch: (userId: number, result: PlayerProfile.MatchResult) -> boolean,
	-- Counts a finished round of Punch Park. Returns the player's best score after it and whether this round beat it,
	-- or nil if their data is not loaded.
	recordParkScore: (player: Player, score: number) -> (number?, boolean),
	-- The player's best Punch Park score, or nil if their data is not loaded.
	parkBest: (player: Player) -> number?,
	-- Turns one of the player's switches from the settings window on or off. Returns whether it changed (false if it
	-- was already so, or their data is not loaded).
	setSetting: (player: Player, setting: PlayerProfile.Setting, on: boolean) -> boolean,
	stop: () -> (),
}

return {}
