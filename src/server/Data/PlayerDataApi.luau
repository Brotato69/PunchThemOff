--!strict

-- What the rest of the game may ask of a player's saved data (as in Bombastic). It has its own file, apart from the code
-- that does the saving (PlayerData), so a service that only needs to ask does not have to load the data library, and
-- can be tested with a stand-in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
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
	-- Which bonuses a match played on `day` (Calendar.dayOf) pays the player on top: their first match ever, and their
	-- first that day. Nil if their data is not loaded.
	matchBonuses: (player: Player, day: number) -> PlayerProfile.MatchBonuses?,
	-- Counts a finished match for a player, with what it paid them. Returns what they have after it, or nil if their
	-- data is not loaded.
	recordMatch: (player: Player, result: PlayerProfile.MatchResult) -> PlayerProfile.Totals?,
	-- Counts a finished round of Punch Park and pays the coins it earned, up to the daily limit. Nil if the player's
	-- data is not loaded.
	recordParkRound: (player: Player, score: number, coins: number) -> ParkRound?,
	-- The player's best Punch Park score, or nil if their data is not loaded.
	parkBest: (player: Player) -> number?,
	-- Turns one of the player's switches from the settings window on or off. Returns whether it changed (false if it
	-- was already so, or their data is not loaded).
	setSetting: (player: Player, setting: PlayerProfile.Setting, on: boolean) -> boolean,
	-- Buys an item in the coin shop for the player (see Cosmetics.buy). Nil if their data is not loaded.
	buy: (player: Player, id: string) -> Purchase?,
	-- Puts an item the player owns in its slot, or empties the comic text or title slot with "" (see Cosmetics.equip).
	-- Nil if their data is not loaded.
	equip: (player: Player, category: Catalogue.Category, id: string) -> Cosmetics.EquipResult?,
	-- The player looked at a category in the Locker, so nothing in it is new any more. Returns whether anything changed.
	markSeen: (player: Player, category: Catalogue.Category) -> boolean,
	-- What the player wears in each slot (by category), or nil if their data is not loaded.
	equipped: (player: Player) -> { [string]: string }?,
	-- Adds something to do with a player who is leaving the game just before their data is saved and put away (for
	-- example paying them for the match they leave). It runs while their data can still be changed.
	onLeaving: (hook: (player: Player) -> ()) -> (),
	stop: () -> (),
}

-- What buying an item did: the answer, the coins it cost (0 unless it was bought), and the player's coins after it.
export type Purchase = {
	result: Cosmetics.BuyResult,
	price: number,
	balance: number,
}

-- What a finished round of Punch Park did to a player's data.
export type ParkRound = {
	-- Their best score after it, and whether this round beat it.
	best: number,
	beaten: boolean,
	-- The coins it paid, whether the daily limit held some or all of them back, and the player's coins after it.
	coins: number,
	capped: boolean,
	balance: number,
}

return {}
