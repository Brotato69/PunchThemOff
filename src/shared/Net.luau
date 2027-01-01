--!strict

-- Every message between the server and the players' screens is defined here, and nowhere else.
-- Remo creates the remotes and checks what arrives against the validators given to `remote(...)`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(script.Parent.Game.Catalogue)
local Feed = require(script.Parent.Game.Feed)
local Payout = require(script.Parent.Game.Payout)
local PlayerProfile = require(script.Parent.Game.PlayerProfile)
local RewardNotes = require(script.Parent.Game.RewardNotes)
local Remo = require(ReplicatedStorage.Packages.Remo)
local t = require(ReplicatedStorage.Packages.t)

-- One update of the game state, as CharmSync sends it: everything at once ("init"), or only what changed ("patch").
-- (Described here instead of borrowed from CharmSync, so this file does not load that package, which the tests cannot.)
export type SyncPayload = { type: "init", data: { [string]: any } } | { type: "patch", data: { [string]: any } }

-- What the server answers when a screen asks to open a box: what happened (Opened, NoBox, InMatch, TooFast or
-- NotReady), the item that was in it ("" if none), and the coins it turned into if the player already had it.
export type BoxAnswer = {
	result: string,
	item: string,
	coins: number,
}

type NetMap = {
	-- Screen -> server: "I am ready, start sending me the game state."
	ready: Remo.ClientToServer<>,
	-- Server -> screen: game state updates (Charm Sync payloads).
	sync: Remo.ServerToClient<{ SyncPayload }>,
	-- Screen -> server: "I pressed punch", with a number the screen gives this punch. The number decides nothing: it only
	-- comes back with what is said about this punch, so the screen knows which one is meant. The server decides where the
	-- glove goes and what it hits, so asking is harmless.
	punch: Remo.ClientToServer<number>,
	-- Server -> one screen: your punch with this number does not count (it was not allowed, or it was stopped), so its
	-- glove springs back and the player can walk again. A punch that does start gets no answer.
	punchStopped: Remo.ServerToClient<number>,
	-- Server -> every other screen: this player (their id) started a punch, so their glove is drawn shooting out. The
	-- puncher's own screen already drew it when they pressed.
	punched: Remo.ServerToClient<number>,
	-- Server -> all screens: this player's glove (their id) hit this character, touching it here, and the damage it has
	-- now (with this punch counted; 0 for a pop of Punch-a-Pop). The damage decides how big the hit looks. Then comes the
	-- number the puncher's screen gave the punch (0 for a test fighter), and last the way the glove went and where the
	-- middle of the character was, so every screen knows how it is thrown before it sees it fly (see HitPop).
	hit: Remo.ServerToClient<number, Model, Vector3, number, number, Vector3, Vector3>,
	-- Server -> all screens: the gloves of these fighters (their ids) clashed here. Nobody was hit: their gloves spring
	-- back and they hop back from this place (the server moves them). Last come the numbers their screens gave their
	-- punches, in the same order.
	clash: Remo.ServerToClient<{ number }, Vector3, { number }>,
	-- Server -> all screens: a fighter went out of the match (for the knock-off feed).
	feed: Remo.ServerToClient<Feed.Event>,
	-- Screen -> server: "remember this switch from my settings window". The screen already follows it by itself.
	setSetting: Remo.ClientToServer<PlayerProfile.Setting, boolean>,
	-- Screen -> server: "switch me to AFK" (true) or "I want to play again" (false).
	setAfk: Remo.ClientToServer<boolean>,
	-- Screen -> server: "I was knocked out; take me back to the lobby instead of watching the rest of the fight."
	backToLobby: Remo.ClientToServer<>,
	-- Server -> the screen of a player who was knocked off: this player's (or test fighter's) punch threw you into the
	-- water here, at this server time. The screen shows it again, if it has seen all of it (the knockout replay).
	knockoutReplay: Remo.ServerToClient<number, Vector3, number>,
	-- Server -> one screen: your round of Punch-a-Pop runs until this server time, and you have this many points so far.
	parkRound: Remo.ServerToClient<number, number>,
	-- Server -> one screen: your round of Punch-a-Pop is over, with this score; your best is now this, whether this round
	-- beat it, the coins it paid, and whether the daily coin limit held some or all of them back.
	parkResult: Remo.ServerToClient<number, number, boolean, number, boolean>,
	-- Server -> one screen: something you did in the lobby paid off, in these words, with this many coins (0 when the
	-- daily limit held them all back).
	lobbyReward: Remo.ServerToClient<string, number>,
	-- Server -> one screen: what the match you were in paid you (for the pop-up in the lobby).
	payout: Remo.ServerToClient<Payout.Payout>,
	-- Server -> one screen: you did nothing in a few matches in a row, so you were switched to AFK.
	afkNotice: Remo.ServerToClient<>,
	-- Server -> one screen: your saved data could not be loaded, and you are about to be sent out of the game.
	dataFailed: Remo.ServerToClient<>,
	-- Screen -> server: "buy this item (its id) in the coin shop". The answer says what happened: Bought (and now worn),
	-- Owned, NotForSale, TooPoor, InMatch, TooFast or NotReady.
	buyItem: Remo.AsyncRemote<(string), (string)>,
	-- Screen -> server, only for the analytics: the player opened the shop, looked at a part of it or at an item (its id),
	-- or closed it without looking at any item. The server counts each once per visit (see GameAnalytics).
	shopUi: Remo.ClientToServer<string, string>,
	-- Screen -> server: "wear this item in this slot" ("" empties the comic text or title slot). The answer: Equipped,
	-- NotOwned, WrongSlot, InMatch, TooFast or NotReady.
	equipItem: Remo.AsyncRemote<(Catalogue.Category, string), (string)>,
	-- Screen -> server: "I looked at this category in the Locker", so nothing in it is new any more.
	markSeen: Remo.ClientToServer<Catalogue.Category>,
	-- Server -> one screen: rewards the player just got on top of a match's payout (quests, the weekly box, Battle Pass
	-- tiers and their rewards, titles), for the pop-ups in the lobby. They are already the player's.
	rewards: Remo.ServerToClient<{ RewardNotes.Note }>,
	-- Screen -> server: "open one of my boxes". The server draws what is in it (see Boxes).
	openBox: Remo.AsyncRemote<(), (BoxAnswer)>,
	-- Screen -> server: "I looked at the Battle Pass", so its button's dot goes away.
	passSeen: Remo.ClientToServer<>,
}

-- The longest item id a screen may send. Every id in the catalogue is far shorter.
local MAX_ITEM_ID_LENGTH = 40

-- An item id as a screen may send it: a short string ("" for an empty slot).
local function isItemId(value: unknown): boolean
	return typeof(value) == "string" and #value <= MAX_ITEM_ID_LENGTH
end
local isCategory = t.valueOf(Catalogue.CATEGORIES)

-- The number a screen gives a punch: a whole number from 1. Nobody ever gets near the largest one.
local MAX_PRESS = 2 ^ 31
local function isPress(value: unknown): boolean
	return typeof(value) == "number" and value >= 1 and value <= MAX_PRESS and value % 1 == 0
end

local Net: Remo.Remotes<NetMap> = Remo.createRemotes({
	ready = Remo.remote(),
	sync = Remo.remote(t.array(t.interface({ type = t.string, data = t.table }))),
	punch = Remo.remote(isPress),
	punchStopped = Remo.remote(t.number),
	punched = Remo.remote(t.number),
	hit = Remo.remote(t.number, t.instanceIsA("Model"), t.Vector3, t.number, t.number, t.Vector3, t.Vector3),
	clash = Remo.remote(t.array(t.number), t.Vector3, t.array(t.number)),
	feed = Remo.remote(t.interface({
		kind = t.literal("KnockedOff", "Fell", "Left"),
		victimId = t.number,
		victim = t.string,
		puncher = t.string,
	})),
	setSetting = Remo.remote(t.literal("ScreenShake", "Music", "SoundEffects"), t.boolean),
	setAfk = Remo.remote(t.boolean),
	backToLobby = Remo.remote(),
	knockoutReplay = Remo.remote(t.number, t.Vector3, t.number),
	parkRound = Remo.remote(t.number, t.number),
	parkResult = Remo.remote(t.number, t.number, t.boolean, t.number, t.boolean),
	lobbyReward = Remo.remote(t.string, t.number),
	payout = Remo.remote(t.interface({
		lines = t.array(t.interface({
			kind = t.literal(
				"TakingPart",
				"Alive",
				"KnockOffs",
				"Place",
				"Draw",
				"FirstMatch",
				"FirstOfDay",
				"Boost",
				"Friend"
			),
			count = t.number,
			coins = t.number,
		})),
		coins = t.number,
		xp = t.number,
		summary = t.optional(t.interface({
			place = t.number,
			secondsAlive = t.number,
			hitCount = t.number,
			knockOffs = t.number,
			drew = t.boolean,
		})),
	})),
	afkNotice = Remo.remote(),
	dataFailed = Remo.remote(),
	shopUi = Remo.remote(
		t.literal("ShopOpened", "ShopSectionViewed", "ShopItemPreviewed", "ShopClosedWithoutPreview"),
		isItemId
	),
	buyItem = Remo.remote(isItemId).returns(t.string),
	equipItem = Remo.remote(isCategory, isItemId).returns(t.string),
	markSeen = Remo.remote(isCategory),
	rewards = Remo.remote(t.array(t.interface({
		kind = t.literal(
			"Quest",
			"QuestSet",
			"Tier",
			"PassItem",
			"PassCoins",
			"Title",
			"BoughtCoins",
			"BoughtBoost",
			"BoughtPremium",
			"PremiumCoins",
			"BoughtItem"
		),
		id = t.string,
		count = t.number,
		coins = t.number,
		xp = t.number,
		premium = t.boolean,
	}))),
	openBox = Remo.remote().returns(t.interface({ result = t.string, item = t.string, coins = t.number })),
	passSeen = Remo.remote(),
})

return Net
