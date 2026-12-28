--!strict

-- What the rest of the game may ask of a player's saved data (as in Bombastic). It has its own file, apart from the code
-- that does the saving (PlayerData), so a service that only needs to ask does not have to load the data library, and
-- can be tested with a stand-in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(ReplicatedStorage.Shared.Game.BattlePass)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)

export type PlayerData = {
	-- Waits until the player's data has loaded. Returns false if the player left or it could not load.
	waitUntilLoaded: (player: Player) -> boolean,
	-- Whether the player's data is here and can be changed right now.
	isReady: (player: Player) -> boolean,
	-- The player's own data as their screen should see it. Updates whenever the data changes. Nil until it has loaded.
	viewGetter: (player: Player) -> (() -> PlayerProfile.View)?,
	-- Whether the player has done the tutorial (knocked off their own training dummy). Nil if their data is not loaded.
	tutorialDone: (player: Player) -> boolean?,
	-- The player knocked off their training dummy. Pays the tutorial's coins and saves it the first time; returns whether
	-- it was the first time.
	finishTutorial: (player: Player) -> boolean,
	-- Which bonuses a match played on `day` (Calendar.dayOf) pays the player on top: their first match ever, and their
	-- first that day. Nil if their data is not loaded.
	matchBonuses: (player: Player, day: number) -> PlayerProfile.MatchBonuses?,
	-- Counts a finished match for a player, with what it paid them: their quests, Battle Pass tiers and titles move on,
	-- and every reward that earns is given at once (see PlayerProfile.recordMatch). All of it counts, or (if something
	-- fails) none of it. Returns what they have after it, and what it earned on top of its payout, or nil if their data
	-- is not loaded.
	recordMatch: (player: Player, result: PlayerProfile.MatchResult) -> PlayerProfile.Totals?,
	-- Counts a finished round of Punch-a-Pop and pays the coins it earned, up to the lobby's daily limit. Nil if the
	-- player's data is not loaded.
	recordPopRound: (player: Player, score: number, coins: number) -> PopRound?,
	-- The player's best Punch-a-Pop score, or nil if their data is not loaded.
	popBest: (player: Player) -> number?,
	-- Pays coins for something else in the lobby (a hopping dummy), up to the same daily limit. Nil if the player's data
	-- is not loaded.
	payLobby: (player: Player, coins: number) -> LobbyPayment?,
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
	-- Opens one of the player's boxes (see Boxes). Nil if their data is not loaded.
	openBox: (player: Player) -> PlayerProfile.BoxResult?,
	-- The player looked at the Battle Pass, so its button's dot goes away. Returns whether anything changed.
	markPassSeen: (player: Player) -> boolean,
	-- The player bought this season's premium pass (stage 10): it is theirs, every premium reward of the tiers they
	-- reached is given at once, and their screen is told. Returns the rewards given, or nil if they already had it, this
	-- season has no pass, or their data is not loaded.
	unlockPremium: (player: Player) -> { BattlePass.Given }?,
	-- What the coins a match pays the player are multiplied by right now: 2 while they have coin boost time, else 1.
	boostFactor: (player: Player) -> number,
	-- Pays a Robux purchase of a developer product (`purchaseId` is Roblox's id for it) to the player with this user
	-- id, if they are in this server (see PlayerProfile.payReceipt). Waits until the purchase is safely saved, so a
	-- server that stops right after cannot lose it or pay it twice. Returns whether it is paid and saved (false: the
	-- player is not here or left, so Roblox should ask again later), and what it gave (nil if it was paid before).
	payReceipt: (userId: number, purchaseId: string, product: Offers.Product) -> (boolean, PlayerProfile.Paid?),
	-- Gives the player a Robux-only cosmetic whose game pass they own (see PlayerProfile.grantExclusive). Returns
	-- whether it is new to them, or nil if their data is not loaded.
	grantExclusive: (player: Player, id: string) -> boolean?,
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

-- What the lobby paid a player: the coins, whether the daily limit held some or all of them back, and the player's coins
-- after it.
export type LobbyPayment = {
	coins: number,
	capped: boolean,
	balance: number,
}

-- What a finished round of Punch-a-Pop did to a player's data: what it paid, their best score after it, and whether this
-- round beat it.
export type PopRound = LobbyPayment & {
	best: number,
	beaten: boolean,
}

return {}
