--!strict

-- Every number you can tune lives here, so the game can be tuned while playing without hunting through the code.
-- These are starting values from the design document, not final answers.

export type ArenaSettings = {
	-- Where the middle of the platform's top surface is.
	center: Vector3,
	-- How far it is across the platform, from one flat side to the opposite one, in studs.
	across: number,
	-- How many rings of tiles the octagon has, from the middle outwards. The middle ring is one octagon cut into 8
	-- wedges; every other ring is a band of 8 tiles, one per side.
	rings: number,
	-- How thick each tile is, in studs.
	tileThickness: number,
	-- How far above the water the top of the platform floats, in studs.
	heightAboveWater: number,
	-- How far in from the outer edge the start spots are, in studs.
	startSpotInset: number,
	-- How many start spots there are around the rim (one per side of the octagon).
	startSpots: number,
	-- The water around the platform: how far it reaches from the middle in every direction, and how deep it is.
	waterRadius: number,
	waterDepth: number,
}

-- The falling tiles. Times are in seconds after "GO!".
export type TileSettings = {
	-- The opening: nothing falls before this.
	firstFallAt: number,
	-- How many neighbouring tiles of a ring fall together (one section), and how long after one section the next one
	-- falls. The outer ring goes first, then the middle ring.
	sectionSize: number,
	sectionEvery: number,
	-- After both rings, the centre pieces fall one at a time, this far apart (the first one sectionEvery after the last
	-- section), until none are left, so every fight ends.
	centreEvery: number,
	-- How long a tile flashes and shakes before it drops.
	warnSeconds: number,
	-- How long a dropped tile takes to sink out of sight. It stops holding anyone up the moment it drops.
	fallSeconds: number,
	-- A fight that still goes on this many seconds after the last tile fell is stuck, and is written to the log.
	stuckAfterSeconds: number,
}

export type GloveSettings = {
	-- How far the glove reaches, in studs.
	reach: number,
	-- How long the glove takes to shoot out, and to spring back, in seconds.
	extendTime: number,
	retractTime: number,
	-- How much late a hit may arrive and still count, to make up for lag, in seconds. The server checks the glove
	-- against where the other players were this long ago, as well as where they are now.
	lagForgiveness: number,
	-- The server sees a player's body later than their button: 0.15 to 0.3 seconds, measured in Studio on 23 Dec 2026. So
	-- someone who punches while running, turning or jumping is still on their way when the press arrives. For this long
	-- after it, in seconds, the server looks where they came to a stop and which way they face, and sends the glove from
	-- there (see PunchAim), but never further than this many studs from where it saw them at the press.
	settleSeconds: number,
	settleStuds: number,
	-- A player's screen draws everyone else this much later than the server has them, in seconds (and their ping on top).
	-- It shows a hit of their own punch at the touch when the glove also reaches where the other is by then (see OwnHits).
	drawnLateSeconds: number,
	-- How much earlier than the glove is back a new punch may be asked for, in seconds, so a player pressing right
	-- away is not refused because their message arrived a moment early.
	startSlack: number,
	-- Over a run of punches, how much earlier than due all those early starts together may be, in seconds. Lag can make
	-- one punch arrive a moment early (startSlack), but nobody punches faster than one punch per glove cycle on average,
	-- so a cheater asking early every time gains nothing.
	runSlack: number,
	-- A punch that hits nobody keeps the player locked this much longer, in seconds, so timing beats button mashing.
	missRecovery: number,
	-- How far in front of the middle of a standard avatar's body the glove is held when it is not punching, in studs.
	-- Every avatar holds it as far in front of its own chest (see AvatarGeometry.punchOrigin).
	heldDistance: number,
	-- How high above the middle the glove is held, in studs.
	heldHeight: number,
	-- How deep a standard avatar's chest is, front to back, in studs, and how high on its chest the glove is held (this
	-- share of the chest's height above its middle). Together they put the glove of a standard avatar where it always
	-- was, and every other avatar's glove at the same place on its own chest.
	standardChestDepth: number,
	heldChestShare: number,
	-- The middle of the glove is never held higher than this above the floor its owner stands on, in studs. Roblox
	-- avatars are 4 to 10 studs tall: without this, a tall one would punch right over the head of a small one (and over
	-- the pops of Punch-a-Pop). A standard avatar holds its glove lower than this anyway.
	heldMostHeight: number,
	-- How big the glove is for hits (the ball of the fist, its radius), in studs. It is the same for every avatar and
	-- every glove skin.
	hitRadius: number,
	-- A body is hit where its real head, torso, arms and legs are (the owner's decision of 23 Dec 2026), and a glove
	-- this much short of one still counts, in studs, for curved body shapes. A starting value to check against what
	-- punches look like.
	bodyContactTolerance: number,
	-- The pops of Punch-a-Pop are no avatars: each counts as a round body of this radius, this far below and above its
	-- middle, in studs, with its middle this high above the floor.
	bodyRadius: number,
	bodyBelow: number,
	bodyAbove: number,
	standardMiddle: number,
	-- A glove clash: two gloves on their way out touch (their middles are no further apart than two glove radii,
	-- `hitRadius` each). Nobody is hit, both gloves spring back, and each player hops back from where the gloves met:
	-- this far along the ground, this high in the middle of the hop, in this many seconds. They can punch again once their
	-- glove is back and they have landed, whichever is later.
	clashHopDistance: number,
	clashHopHeight: number,
	clashHopSeconds: number,
	-- How often a player's screen may say that punch was pressed. A real screen never comes near this.
	pressLimit: RequestLimit,
}

export type DamageSettings = {
	-- How much damage percentage one punch adds.
	perPunch: number,
	-- After standing up, how long a player cannot be hit, in seconds.
	protectionAfterStandingUp: number,
}

-- How hard a punch throws the player it hits. The throw is a speed, in studs per second: straight up, and sideways
-- along the punch. The sideways part depends on the damage the player has after the hit (as in Smash), so the punch
-- that takes a player to 100% is the one that throws them off.
export type KnockbackSettings = {
	-- How fast a hit throws upwards. The same at any damage, so a damaged player flies further but not longer.
	up: number,
	-- How fast a hit throws sideways when the player has 0% and 100% damage after it.
	side: number,
	sideAt100: number,
	-- How the sideways throw grows between those two: 1 grows evenly, higher grows slowly at first and steeply near
	-- 100%. Past 100% it keeps growing.
	growth: number,
}

-- How long a player stays down after a hit, before getting back up.
export type KnockdownSettings = {
	-- At least this long after the last hit, in seconds.
	minDownSeconds: number,
	-- Lying still on the floor for this long, in seconds. A body moving slower than `stillSpeed` (studs per second)
	-- counts as lying still.
	lieSeconds: number,
	stillSpeed: number,
	-- Never longer than this after the last hit (for a body that keeps sliding or twitching), as long as it is over
	-- the floor, in seconds.
	maxDownSeconds: number,
	-- Follow-up hits only land this long after the first hit of a knockdown, in seconds (a combo). After that the body
	-- cannot be hit until it has stood up and its protection is over, so nobody is kept on the floor for good.
	comboSeconds: number,
	-- How often the server looks at a body that is down, in seconds.
	checkSeconds: number,
}

-- How a limp body behaves (taken from Bombastic).
export type RagdollSettings = {
	-- How far a limp joint can bend, and twist, before it stops, in degrees.
	jointConeDegrees: number,
	jointTwistDegrees: number,
	-- Getting back up: the body glides upright onto the floor under it in this many seconds, and is let go this many
	-- studs above it. The floor is looked for this far below the body, in studs.
	standUpSeconds: number,
	floorGap: number,
	standUpFloorReach: number,
	-- A body counts as over the floor when there is floor this far below its legs, in studs.
	landedReach: number,
	-- After standing up, the body cannot fall over stiffly for this long, in seconds. That covers the moment the
	-- player's computer takes control of the character again.
	settleSeconds: number,
}

export type MatchSettings = {
	-- Players needed (who are not AFK) before the lobby countdown starts, and the most that fight in one match.
	minPlayers: number,
	maxPlayers: number,
	-- The lobby countdown before a match starts, in seconds.
	lobbyCountdown: number,
	-- The 3-2-1 on the platform before the fight, in seconds. Nobody can move or punch during it.
	introSeconds: number,
	-- How long "GO!" stays on screen when the fight starts, in seconds.
	goShownFor: number,
	-- How long the winner's name stays on screen, in seconds.
	winnerShownFor: number,
	-- A knock-off counts for the last player who hit the one who fell, if that hit was at most this many seconds
	-- before the fall (long enough for the flight, getting up and stumbling off the edge).
	creditSeconds: number,
	-- A fighter who fell in the water is taken out of the world this many seconds later (after the splash), and then
	-- watches the rest of the fight.
	removeBodySeconds: number,
	-- A fighter who has no living body for this many seconds during the fight is out (see MissingBodies).
	missingBodySeconds: number,
}

-- The referee: during a fight the server watches where every fighter really is. A player's own computer moves their
-- character (that keeps walking smooth), so a cheater could walk while their glove is out, run faster than anyone,
-- jump across the platform or hang in the air over the water. The server cannot stop their computer, but it sees where
-- the character ends up, and puts it right. Every limit is generous, so lag never gets an honest player put back.
export type RefereeSettings = {
	-- How often the server looks, in seconds.
	checkSeconds: number,
	-- While their glove is out, a player may drift this far from where they came to a stop (along the ground), and rise
	-- this far, before the server puts them back there. In studs; a lagging screen drifts a little.
	punchMoveStuds: number,
	punchRiseStuds: number,
	-- The server sees a player's body later than their button: a punch pressed while running reaches it about 0.15 to
	-- 0.25 seconds before the body has come to where it was pressed (measured in Studio on 23 Dec 2026, 3 to 5 studs
	-- further on; a hiccup in the connection can make it a second late). So for this long after the press, in seconds,
	-- the body may still come to a stop, and only the limits below hold. Then the place it has to stay in counts.
	punchSettleSeconds: number,
	-- The last moment of a punch, in seconds, is not judged either: its end reaches the server late too.
	punchEdgeSeconds: number,
	-- Walking: nobody may cover more ground than this many times walking speed, measured over this many seconds. Over a
	-- long stretch a lag spike evens out: only one longer than half of it could look too fast.
	speedFactor: number,
	speedWindowSeconds: number,
	-- Moving further than this (studs) within this many seconds is a jump nobody can walk (a teleport): they go back
	-- at once. (The server sees a jump on a player's screen smoothed out over about 0.3 seconds.)
	teleportStuds: number,
	teleportSeconds: number,
	-- A player who was put back cannot punch for this long, in seconds.
	punchBlockSeconds: number,
	-- Feet at most this far (studs) above something solid count as standing on it. Water is never something to stand on.
	groundMarginStuds: number,
	-- With nothing to stand on for this long (seconds), and not falling faster than `fallingSpeed` (studs per second),
	-- the server takes over the character: someone really falling keeps falling, and a character held in the air drops.
	-- A jump lasts about half a second, and a real fall is far faster than this after a moment.
	holdAirSeconds: number,
	fallingSpeed: number,
	-- The server gives such a character back once it stands again, or after this long (seconds) at most.
	holdMaxSeconds: number,
}

-- The lobby: a compact island next to the arena where players wait. Its left half (as seen from where players appear,
-- facing the arena) is the field of Punch-a-Pop; the spawn, the tutorial, the hopping dummies and the weekly wins board
-- are on the right. How it looks is LobbyArt's.
export type LobbySettings = {
	-- The middle of the lobby's floor (its top surface), and the size of the floor along X and Z, in studs.
	center: Vector3,
	size: Vector2,
	-- Where players appear, facing the arena, from the middle of the floor.
	spawnOffset: Vector3,
	-- Where the field of Punch-a-Pop is, from the middle of the floor, and its size.
	miniGameOffset: Vector3,
	miniGameSize: Vector2,
	-- Where the weekly wins leaderboard stands, from the middle of the floor. It faces the spawn.
	leaderboardOffset: Vector3,
	-- A player in the lobby who dies (or resets) comes back after this many seconds.
	respawnSeconds: number,
	-- When Roblox could not make a player's character, it is asked again after these waits, in seconds. The last one
	-- counts again and again, until it works.
	respawnRetrySeconds: { number },
}

-- Punch-a-Pop, the lobby mini-game: 24 holes everyone in the field shares. Walking into the field starts a player's own
-- timer, and the first valid punch on a pop gets its points. The best score is saved. When pops come up, and what they
-- are worth, is in LobbyActivitySettings.
export type ParkSettings = {
	-- How long a round lasts, in seconds.
	roundSeconds: number,
	-- How long a hole stays empty after its pop went down, in seconds.
	targetDownSeconds: number,
	-- The holes stand in rows around the middle of the field: how many across (X) and along (Z), and how far apart, in
	-- studs from middle to middle.
	columns: number,
	rows: number,
	spacing: Vector2,
	-- Where the scoreboard stands, from the middle of the field (across, along), in studs.
	board: Vector2,
	-- How many players the scoreboard ranks.
	boardSize: number,
	-- The coins a round pays: one for every `pointsPerCoin` points, at most `coinsPerRound`.
	pointsPerCoin: number,
	coinsPerRound: number,
	-- The most coins a player earns in a day with everything in the lobby that can be done again and again (Punch-a-Pop
	-- and the hopping dummies together), so matches stay the main way to earn. The day changes at 00:00 UTC.
	coinsPerDay: number,
}

-- What there is to do in the lobby: the three-punch tutorial, the pops of Punch-a-Pop, and the dummies that hop around
-- on the right. Every number is a starting value, to tune after playtests.
export type LobbyActivitySettings = {
	-- The tutorial: this many punches send a new player's own dummy flying, which pays these coins, once.
	tutorialHits: number,
	tutorialCoins: number,
	-- The places for it, along the right waterfront: how many there are, where the first one is and how far apart they
	-- are (along Z), and where the player and the dummy stand (along X), in studs from the middle of the floor. The
	-- dummy has the water behind it.
	tutorialSlots: number,
	tutorialFirstZ: number,
	tutorialSpacing: number,
	tutorialSpawnX: number,
	tutorialDummyX: number,
	-- A punch before the last one knocks the dummy back this far (studs); it swings back in this many seconds.
	tutorialRecoil: number,
	tutorialResetSeconds: number,
	-- The dummy is gone this many seconds after the last punch.
	tutorialFinishSeconds: number,
	-- How often the server looks at the lobby (who is in the field, which dummy fell), in seconds.
	lobbyCheckSeconds: number,
	-- How long a pop stays up when nobody punches it. For `popGraceSeconds` after that a punch still counts, because a
	-- player's screen runs a little behind the server.
	popVisibleSeconds: number,
	popGraceSeconds: number,
	-- How many pops are up at once: this many, plus this many more for every player in the field.
	popMinTargets: number,
	popTargetsPerPlayer: number,
	-- The chance that a pop is golden (0 to 1), and the points it gives. A red one gives 1.
	popGoldChance: number,
	popGoldPoints: number,
	-- A player who stays in the field starts their next round this long after the last one, in seconds.
	popRestartSeconds: number,
	-- The hopping dummies: how many there are, where they hop around (the middle of that place, from the middle of the
	-- floor along X and Z, and half its size, in studs), how they move, and how soon after a fall a new one comes, in
	-- seconds.
	roamingCount: number,
	roamingCenter: Vector2,
	roamingHalfSize: Vector2,
	roamingWalkSpeed: number,
	roamingJumpHeight: number,
	roamingHopSeconds: number,
	roamingRespawnSeconds: number,
	-- No hop is shorter than this, in studs. (Roblox does not make a body walk to a spot right beside it, so the dummy
	-- would only jump up and down.)
	roamingLeastHop: number,
	-- A dummy that falls counts for the player who hit it last, if that was at most this many seconds before.
	roamingCreditSeconds: number,
	-- Knocking off a dummy pays these coins.
	normalKnockOffCoins: number,
	-- The golden dummy: everyone who hit it in the last `contributionSeconds` gets `rareHitCoins` when it is knocked off,
	-- and the last one to hit it gets `rareFinishCoins` on top.
	contributionSeconds: number,
	rareHitCoins: number,
	rareFinishCoins: number,
	-- It comes this long after the last one left (somewhere between these two), and leaves again after its lifetime, in
	-- seconds.
	rareMinSeconds: number,
	rareMaxSeconds: number,
	rareLifetimeSeconds: number,
	-- How long the message about a lobby reward stays on the screen, in seconds.
	lobbyToastSeconds: number,
}

-- The coins and XP a match pays every fighter (see Payout). XP is the XP for taking part and the coins from time alive,
-- knock-offs and placement; the first-match, first-of-the-day and friend bonuses add coins only.
export type RewardSettings = {
	-- For every fighter who took part (walked or punched during the fight): the coins, and the XP. They are set apart, so
	-- the coins can be tuned without making the Battle Pass faster or slower.
	takingPart: number,
	takingPartXp: number,
	-- `aliveCoins` for every whole `aliveSeconds` a fighter stays in the fight, counted from "GO!".
	aliveCoins: number,
	aliveSeconds: number,
	-- For each player a fighter knocked off.
	knockOff: number,
	-- For 1st, 2nd and 3rd place. Players who draw all get the second-place bonus.
	placement: { number },
	-- Once for a player's first match ever, and for their first match of each day (the day changes at 00:00 UTC).
	firstMatch: number,
	firstOfDay: number,
	-- A player with a friend in the same server gets this many percent more coins from a match.
	friendBonusPercent: number,
}

-- Asking Roblox whether two players are friends (for the friend bonus) can fail for a moment: each pair is asked this
-- many times, this many seconds apart, before they count as not friends.
export type FriendSettings = {
	checkAttempts: number,
	checkRetrySeconds: number,
}

-- How many requests a player's screen may send in a quick burst, and how many a second over a longer time.
export type RequestLimit = {
	burst: number,
	perSecond: number,
}

-- The coin shop and the Locker (stage 8). The items themselves are listed in Game/Catalogue.luau.
export type ShopSettings = {
	-- What an item costs in the coin shop, by its rarity.
	prices: { Common: number, Rare: number, Epic: number, Legendary: number },
	-- How many shop items the shop's Featured tab has. They change every Monday at 00:00 UTC.
	featuredCount: number,
	-- Buying something that costs at least this many coins asks "Sure?" first, so a slip of the finger cannot spend a lot.
	confirmFromPrice: number,
	-- How often a screen may ask to buy, to equip, and to mark new items as seen.
	buyLimit: RequestLimit,
	equipLimit: RequestLimit,
	seenLimit: RequestLimit,
	-- An item a player gets again (from a box, or a Battle Pass reward they already have) turns into this share of what
	-- its rarity costs in the shop, in coins.
	duplicateShare: number,
	-- For the analytics a screen tells the server which parts of the shop and which items the player looked at: how often
	-- it may, and how many different ones count in one visit.
	uiSignalLimit: RequestLimit,
	uiSignalsPerVisit: number,
}

-- The Battle Pass (stage 9). Which reward is on which tier is listed per season in Game/Seasons.luau.
export type PassSettings = {
	-- The Monday the first season starts on, as a date (UTC). Every season lasts `seasonWeeks` weeks and the next one
	-- starts right after it, so every season starts and ends on a Monday at 00:00 UTC.
	firstSeason: { year: number, month: number, day: number },
	seasonWeeks: number,
	-- How many tiers the pass has, and how much XP each tier costs. At the last tier, XP stops counting for the pass.
	tiers: number,
	tierXp: number,
	-- The coins a tier gives on the free and on the premium track when it has no item there.
	freeCoins: number,
	premiumCoins: number,
	-- How often a screen may say the player looked at the pass (for the Battle Pass button's dot).
	seenLimit: RequestLimit,
}

-- One quest: what counts (matches played, players knocked off or matches won), how many it takes, and what it pays.
export type Quest = {
	-- Its name in the saved data. Never change it, or players lose their progress on it.
	id: string,
	stat: "played" | "knockOffs" | "wins",
	goal: number,
	coins: number,
	xp: number,
}

-- The quests (stage 9). Daily quests start again at 00:00 UTC, weekly quests on Monday at 00:00 UTC. Only matches the
-- player took part in count (walked or punched), and the lobby never counts. Finishing every weekly quest gives a box.
export type QuestSettings = {
	daily: { Quest },
	weekly: { Quest },
	-- How often the server looks whether a new day, week or season has started for the players in it, in seconds.
	refreshSeconds: number,
}

-- The boxes earned by finishing the weekly quests (stage 9). They are never sold and never come from anything bought.
-- A box holds one item from the coin shop.
export type BoxSettings = {
	-- The chance of each rarity, in percent (they add up to 100). The opening screen shows them.
	odds: { Common: number, Rare: number, Epic: number, Legendary: number },
	-- How often a screen may ask to open a box.
	openLimit: RequestLimit,
}

-- One bundle of coins sold for Robux (stage 10).
export type CoinBundle = {
	-- Its name in the analytics. Never change it.
	id: string,
	coins: number,
	-- The price to give it on Roblox (a placeholder until the owner decides). The shop shows the price Roblox has.
	robux: number,
	-- Its developer product on Roblox. 0 until the owner makes it: the shop then shows it as "coming soon".
	productId: number,
}

-- One Robux-only cosmetic (an item in Game/Catalogue.luau whose source is "Robux"), sold as a game pass: bought once
-- and owned forever.
export type Exclusive = {
	item: string,
	-- The price to give it on Roblox (a placeholder until the owner decides). The shop shows the price Roblox has.
	robux: number,
	-- Its game pass on Roblox. 0 until the owner makes it: the shop then shows it as "coming soon".
	passId: number,
}

-- What Robux buys (stage 10): coins, a coin boost, the three exclusive cosmetics and each season's premium Battle Pass.
-- Nothing for sale changes how the game plays. The prices and ids are placeholders until the owner makes the products
-- on Roblox (see docs/robux-setup.md).
export type RobuxSettings = {
	coinBundles: { CoinBundle },
	-- The coin boost: what it multiplies the coins a match pays by, how long one lasts (in seconds of being in the game:
	-- it does not run while the player is away), its price and its developer product. Buying it again adds its time
	-- and never raises the multiplier, and there is no limit to how much time a player can hold.
	boost: { factor: number, seconds: number, robux: number, productId: number },
	exclusives: { Exclusive },
	-- The premium Battle Pass: its price, and its developer product for each season, by season number (a new product
	-- every season, because a game pass can be bought only once). A purchase that cannot unlock it (the player has it
	-- already, or its season is over) pays `insteadCoins` coins instead, so a purchase is never lost.
	premium: { robux: number, products: { [number]: number }, insteadCoins: number },
	-- How many of a player's latest purchases their saved data remembers, so a purchase Roblox reports twice pays once.
	receiptsKept: number,
	-- How often a running boost's time is counted down (and the player told when it runs out), in seconds.
	boostTickSeconds: number,
	-- How many times the game asks Roblox something (whether a player owns a game pass, or an offer's price for the shop)
	-- before giving up (until the player's next visit), and how long it waits between tries, in seconds.
	askTries: number,
	askRetrySeconds: number,
}

-- The weekly wins leaderboard in the lobby: the players who won the most matches this week, in every server. A new
-- week starts on Monday at 00:00 UTC.
export type LeaderboardSettings = {
	-- The ordered data store that keeps every player's wins this week (see WeeklyWins). In Studio the wins are kept in
	-- memory instead, so testing never puts anything on the live board.
	storeName: string,
	-- How many players the board shows.
	rows: number,
	-- How often the board is read again, in seconds (and right after every win in this server).
	refreshSeconds: number,
}

-- Players who do nothing in a match are switched to AFK, so they cannot keep matches going without playing.
export type IdleSettings = {
	-- A fighter who neither walks `moveStuds` nor punches in a whole match was idle. One who is idle this many matches
	-- in a row is switched to AFK and sits out until they tap the AFK button again.
	matchesToAfk: number,
	moveStuds: number,
	-- Walking only counts this long after the fight started, and positions are looked at this often, in seconds.
	settleSeconds: number,
	checkSeconds: number,
}

-- Saved player data (with ProfileStore).
export type DataSettings = {
	-- The data store the game saves to. Studio saves to its own, so tests never touch real players' data.
	storeName: string,
	studioStoreName: string,
	-- How long a player whose data cannot be loaded sees the message before being sent out, in seconds.
	failedNoticeSeconds: number,
}

-- How a hit feels (adapted from Bombastic's impact rules). A hit's size is the damage the victim has after it,
-- compared with `fullHitDamage`: the first punch is small, the punch that reaches about 100% is 1.0, and later punches
-- are bigger still. A bigger hit throws further, so it also shakes harder and gets a bigger comic burst.
export type ImpactSettings = {
	fullHitDamage: number,
	-- The smallest and the biggest size a hit counts as, so a small hit still shows and a huge one does not get silly.
	smallestHit: number,
	biggestHit: number,
	-- A hit of size 1.0 shakes the camera of the player who is hit this far (in studs), for `shakeSeconds` plus
	-- `shakeExtraSeconds` (a harder hit shakes a little longer).
	shakeStuds: number,
	shakeSeconds: number,
	shakeExtraSeconds: number,
	-- The picture zooms in by this many degrees of view for a hit of size 1.0, quickly, and eases back out.
	zoomDegrees: number,
	zoomInSeconds: number,
	zoomOutSeconds: number,
	-- The player who landed the punch feels this share of the shake and zoom (0 = nothing), so landing a hit feels
	-- good too.
	attackerShare: number,
	-- Each player in a glove clash feels it like a hit of this size: a small shake.
	clashSize: number,
	-- How loud the hit sounds, as a share of its listed volume, for the smallest and the biggest hits. In between it
	-- grows with the drawn size of the hit.
	quietestHit: number,
	loudestHit: number,
}

-- The look of the effects every screen draws. Sizes are in studs and times in seconds.
export type EffectSettings = {
	-- The comic burst where a punch lands: how wide it is for a hit of size 1.0, and how long it pops up, stays and
	-- fades.
	burstStuds: number,
	burstInSeconds: number,
	burstHoldSeconds: number,
	burstOutSeconds: number,
	-- How long a body that is hit flashes white.
	flashSeconds: number,
	-- A body flies off the moment a screen knows about the hit (see HitPop): in this many seconds it goes to where it
	-- flies this long after the hit, but never further than this many studs along the ground. It does not when it is
	-- drawn further than the last of these, in studs, from where it was hit.
	popSeconds: number,
	popFlightSeconds: number,
	popMostStuds: number,
	popMostGap: number,
	-- A glove that hit a body stops against it until the body flies off (see GloveStop), pressed in this many studs.
	pressStuds: number,
	-- The ring that spreads out from a hit: how wide it grows for a hit of size 1.0, and how long that takes.
	ringStuds: number,
	ringSeconds: number,
	-- The splash when someone lands in the water: how wide its foam ring grows, how high the water jumps, how many
	-- drops fly, and how long it lasts.
	splashRingStuds: number,
	splashHeight: number,
	splashDrops: number,
	splashSeconds: number,
	-- A body that bobs at the surface splashes at most once in this many seconds.
	splashCooldown: number,
	-- A comic text set has a word for a light, a medium and a heavy hit: the hit is medium from this much damage (after
	-- the hit, in %) and heavy from this much. With 33% a punch, that is the 1st, 2nd and 3rd punch.
	comicMediumFrom: number,
	comicHeavyFrom: number,
	-- The plain white spark where two gloves clash: a flash this wide that lasts this long, and this many sparks this
	-- big, flying this fast for this long.
	clashFlashStuds: number,
	clashFlashSeconds: number,
	clashSparks: number,
	clashSparkStuds: number,
	clashSparkSpeed: number,
	clashSparkSeconds: number,
	-- The arms-up pose of a player hopping back from a clash: how far the arms swing up from hanging down (180 is
	-- straight up, more leans them back), how far they spread out to the sides, and how quickly the pose comes and goes
	-- (it goes when the player lands).
	clashArmsUpDegrees: number,
	clashArmsOutDegrees: number,
	clashPoseInSeconds: number,
	clashPoseOutSeconds: number,
}

-- The knockout replay: a player who is punched into the water sees it again right after, in slow motion, as a short film
-- on their own screen (see src/client/Replay). It only shows what happened: nothing here changes the fight.
export type KnockoutReplaySettings = {
	-- Switches the whole replay on or off. Off: nothing is recorded, and the server sends no word of it.
	enabled: boolean,
	-- Only a punch at most this many seconds before the fall is replayed, and only when the player was still down from it.
	maxHitAge: number,

	-- The recording. A fighter's screen remembers this many seconds of every fighter within this many studs, this many
	-- times a second. Bodies and an arena with more parts than these are left out. A player's own body is drawn up to this
	-- much sooner than the server has it: the film starts from where the server hit them (see ReplayFilm).
	historySeconds: number,
	aheadSeconds: number,
	recordStuds: number,
	sampleHz: number,
	maxPartsPerBody: number,
	maxArenaParts: number,
	-- A recording is only shown when it is whole: no longer gap than this, at least this much of it before the hit and
	-- between the hit and the water (in seconds), and into the water no further than this many studs from where the
	-- server says, or this share of how far they flew (the server sees them touch the water a moment sooner, and the
	-- hardest punches throw them hundreds of studs a second).
	maxSampleGap: number,
	minLeadIn: number,
	minFlight: number,
	maxLandingGap: number,
	maxLandingShare: number,
	-- A body that is hit hangs still on a screen before Roblox lets it fly (see HitPop). The film leaves that out: from
	-- this many seconds after the hit at most, slower than this many studs a second, for at least this long. This many
	-- seconds after the hit it surely flies.
	hangSpeed: number,
	hangSeconds: number,
	hangWithin: number,
	flightWithin: number,
	-- After the server's word the body still has to reach the water on this screen, which takes this many seconds at most.
	-- The player sees their own splash for a moment before the film starts. The body is recorded this long under water.
	landingWait: number,
	startDelay: number,
	plungeSeconds: number,

	-- The film. All of it takes this many seconds at most. "Speed" is how fast it runs: 0.5 is half as fast as it was.
	maxPresentation: number,
	-- It starts this many (recorded) seconds before the hit, stands almost still at the hit for a moment, and follows the
	-- fall. A fall that would take too long runs faster in the middle, and starts and ends at `slowestSpeed`. Then comes
	-- the splash.
	leadIn: number,
	leadInSpeed: number,
	holdSeconds: number,
	holdSpeed: number,
	flightSpeed: number,
	slowestSpeed: number,
	splashSeconds: number,
	splashSpeed: number,
	-- The bodies. Their way through the film is made even over this many (recorded) seconds before and after. In a match a
	-- body flies off as stiff as it stood; in the film it leans back up to this many degrees until the splash, and its
	-- arms, legs and head stay behind a little: `trail` is how much (0: not at all), and `trailSeconds` how soon.
	smoothSeconds: number,
	leanDegrees: number,
	trail: number,
	trailSeconds: number,
	-- The stripes that sweep the film onto the screen take this long, and so does the wave that takes it off at the end.
	-- The wave stays until the player stands in the lobby, but never longer than `lobbyWait`.
	wipeSeconds: number,
	waveSeconds: number,
	lobbyWait: number,
	-- The buttons do nothing for this first moment, so a player who was still pressing punch does not skip by accident.
	guardSeconds: number,
	-- How fast the sounds play: slower is also lower.
	soundSpeed: number,

	-- The camera: how many degrees it sees from top to bottom at the punch, during the fall and at the splash.
	punchView: number,
	flightView: number,
	splashView: number,
	-- At the punch it stands beside both players (turned this many degrees towards where the fall goes) and this many
	-- studs above their middle. It shows them with this much room beside them, and at least this many studs from top to
	-- bottom. Just before the hit it moves in by `pushIn`.
	punchTurn: number,
	punchHeight: number,
	punchRoom: number,
	punchTall: number,
	pushIn: number,
	-- At the splash it is this many studs away from it and this high above the water, and looks this high above the splash,
	-- back at the platform. It stands where it sees the puncher beside the splash: this far from the middle of the
	-- picture (0) to its edge (1). A player who falls through a hole in the platform is seen from this far above the
	-- platform instead.
	landingAway: number,
	landingHeight: number,
	landingLook: number,
	puncherShare: number,
	holeHeight: number,
	-- The hit zooms in for a moment, shakes the picture and tilts it. With the Screen shake switch off there is none of
	-- that, and the camera stays straight beside the player.
	kickDegrees: number,
	kickSeconds: number,
	shakeStuds: number,
	shakeSeconds: number,
	tiltDegrees: number,
}

-- The lines on the screen.
export type HudSettings = {
	-- How long a line stays in the knock-off feed, and how many lines it shows at most.
	feedSeconds: number,
	feedLines: number,
	-- How long the payout pop-up stays in the lobby after a match, in seconds (a tap closes it sooner).
	payoutSeconds: number,
	-- The reward pop-ups in the lobby (quests done, Battle Pass tiers, titles): how long each stays, in seconds (a tap
	-- closes it sooner), and how many show at once (the rest wait their turn).
	toastSeconds: number,
	toastsAtOnce: number,
}

-- The background music: one track, over and over. The sound effects are listed in SoundSpots.
export type MusicSettings = {
	-- The Roblox number of the track (the number in its web address). 0 = no music.
	id: number,
	-- How loud: 0 (silent) to 1 (full). It stays well under the sound effects, so a hit is always heard over it.
	volume: number,
	-- The music fades in (and out when switched off) over this long.
	fadeSeconds: number,
}

local arena: ArenaSettings = {
	center = Vector3.new(0, 20, 0),
	across = 65,
	rings = 3,
	tileThickness = 2,
	heightAboveWater = 8,
	startSpotInset = 4,
	startSpots = 8,
	waterRadius = 512,
	waterDepth = 24,
}

-- The design's starting schedule: nothing for 25 s; the outer ring from 25 to 55 s, in 4 sections of 2 tiles; the
-- middle ring from 55 s the same way; then the centre pieces from 85 s, one every 4 s, so the last one goes at 113 s.
local tiles: TileSettings = {
	firstFallAt = 25,
	sectionSize = 2,
	sectionEvery = 7.5,
	centreEvery = 4,
	warnSeconds = 3,
	fallSeconds = 1.2,
	stuckAfterSeconds = 15,
}

local glove: GloveSettings = {
	reach = 8,
	extendTime = 0.25,
	retractTime = 0.25,
	lagForgiveness = 0.1,
	settleSeconds = 0.35,
	settleStuds = 5.5,
	drawnLateSeconds = 0.2,
	startSlack = 0.1,
	runSlack = 0.5,
	missRecovery = 0.2,
	heldDistance = 2,
	heldHeight = 0.5,
	standardChestDepth = 1,
	heldChestShare = 0.25,
	heldMostHeight = 4.3,
	hitRadius = 1,
	-- A starting value from the adaptive hitbox handoff of 23 Dec 2026, to check in playtests.
	bodyContactTolerance = 0.15,
	bodyRadius = 1.5,
	bodyBelow = 3,
	bodyAbove = 2.5,
	standardMiddle = 3,
	-- Starting values from the glove clash design note (22 Dec 2026), to tune while playing.
	clashHopDistance = 2.5,
	clashHopHeight = 1.5,
	clashHopSeconds = 0.35,
	pressLimit = { burst = 5, perSecond = 5 },
}

-- With 33% per punch: the first punch throws about 10 studs, so it feels strong and is dangerous near the edge; the
-- second about 18, so two punches from the middle still leave a player on the platform (the middle is 32 studs from
-- the edge); and the third (99%) throws a player off from anywhere (57 studs or more). Measured in Studio, including the
-- slide after landing: a body slides about 0.6 studs for every stud per second of sideways throw.
local knockback: KnockbackSettings = {
	up = 28,
	side = 15,
	sideAt100 = 82,
	growth = 3.5,
}

local knockdown: KnockdownSettings = {
	minDownSeconds = 0.6,
	lieSeconds = 0.2,
	stillSpeed = 3,
	maxDownSeconds = 3,
	comboSeconds = 1,
	checkSeconds = 0.05,
}

local ragdoll: RagdollSettings = {
	jointConeDegrees = 60,
	jointTwistDegrees = 45,
	standUpSeconds = 0.2,
	floorGap = 0.3,
	standUpFloorReach = 6,
	landedReach = 3,
	settleSeconds = 1,
}

-- Things that only exist while testing in Studio, never in a live game.
export type DevSettings = {
	-- This many test dummies join every match as fighters, so a match can start and be won when testing alone. They
	-- stand still on their start spots. 0 turns them off.
	testFighters: number,
}

local dev: DevSettings = {
	testFighters = 2,
}

local damage: DamageSettings = {
	-- Three punches take a player to 99%.
	perPunch = 33,
	protectionAfterStandingUp = 0.5,
}

local match: MatchSettings = {
	minPlayers = 2,
	maxPlayers = 8,
	lobbyCountdown = 10,
	introSeconds = 3,
	goShownFor = 1,
	winnerShownFor = 3,
	creditSeconds = 6,
	removeBodySeconds = 1,
	missingBodySeconds = 2,
}

-- Starting values: a punching player may drift 2.5 studs (a lagging screen drifts about 1); nobody may average more
-- than 1.5 times walking speed over 1.5 seconds (a stall of up to 0.75 seconds that catches up at once still passes) or
-- cover 20 studs in half a second; and a fighter may be in the air 2 seconds (a jump takes about 0.5).
local referee: RefereeSettings = {
	checkSeconds = 0.1,
	punchMoveStuds = 2.5,
	punchRiseStuds = 2.5,
	punchSettleSeconds = 0.35,
	punchEdgeSeconds = 0.05,
	speedFactor = 1.5,
	speedWindowSeconds = 1.5,
	teleportStuds = 20,
	teleportSeconds = 0.5,
	punchBlockSeconds = 1,
	groundMarginStuds = 3,
	holdAirSeconds = 2,
	fallingSpeed = 12,
	holdMaxSeconds = 3,
}

-- The lobby island sits next to the arena, at the same height, so waiting players can watch the fight. It is far enough
-- away that nobody can jump across, and a fighter thrown onto it is out as if they had touched the water.
local lobby: LobbySettings = {
	center = Vector3.new(0, 20, 130),
	size = Vector2.new(64, 44),
	spawnOffset = Vector3.new(10, 0, 14),
	miniGameOffset = Vector3.new(-16, 0, 0),
	miniGameSize = Vector2.new(32, 44),
	leaderboardOffset = Vector3.new(21, 0, -20),
	respawnSeconds = 2,
	respawnRetrySeconds = { 1, 2, 4, 10 },
}

-- A round of 15 points or more pays the full 5 coins, and 15 such rounds reach the daily limit.
local park: ParkSettings = {
	roundSeconds = 20,
	targetDownSeconds = 0.65,
	columns = 4,
	rows = 6,
	spacing = Vector2.new(7, 6.4),
	board = Vector2.new(0, -20.8),
	boardSize = 5,
	pointsPerCoin = 3,
	coinsPerRound = 5,
	coinsPerDay = 75,
}

-- Starting values from the owner's lobby update of 28 Dec 2026 (docs/codex/RETENTION-HANDOFF.md), not yet tuned with real
-- players.
local lobbyActivities: LobbyActivitySettings = {
	tutorialHits = 3,
	tutorialCoins = 25,
	tutorialSlots = 8,
	tutorialFirstZ = -17.5,
	tutorialSpacing = 5,
	tutorialSpawnX = 23,
	tutorialDummyX = 29,
	tutorialRecoil = 0.7,
	tutorialResetSeconds = 0.22,
	tutorialFinishSeconds = 4,
	lobbyCheckSeconds = 0.15,
	popVisibleSeconds = 2.2,
	popGraceSeconds = 0.25,
	popMinTargets = 3,
	popTargetsPerPlayer = 2,
	popGoldChance = 0.12,
	popGoldPoints = 3,
	popRestartSeconds = 3,
	roamingCount = 4,
	roamingCenter = Vector2.new(12, -3),
	roamingHalfSize = Vector2.new(8, 11),
	roamingWalkSpeed = 11,
	roamingJumpHeight = 5,
	roamingHopSeconds = 1.4,
	roamingRespawnSeconds = 2,
	roamingLeastHop = 4,
	roamingCreditSeconds = 8,
	normalKnockOffCoins = 2,
	contributionSeconds = 25,
	rareHitCoins = 10,
	rareFinishCoins = 15,
	rareMinSeconds = 120,
	rareMaxSeconds = 210,
	rareLifetimeSeconds = 45,
	lobbyToastSeconds = 3,
}

-- The design's starting values: a fighter who takes part and survives 60 s earns 45 coins, plus 10 per knock-off and
-- 40, 20 or 10 for the top three places.
local rewards: RewardSettings = {
	takingPart = 15,
	takingPartXp = 5,
	aliveCoins = 5,
	aliveSeconds = 10,
	knockOff = 10,
	placement = { 40, 20, 10 },
	firstMatch = 50,
	firstOfDay = 25,
	friendBonusPercent = 5,
}

local friends: FriendSettings = {
	checkAttempts = 3,
	checkRetrySeconds = 2,
}

local shop: ShopSettings = {
	prices = { Common = 200, Rare = 600, Epic = 1500, Legendary = 4000 },
	featuredCount = 3,
	confirmFromPrice = 1500,
	buyLimit = { burst = 3, perSecond = 0.5 },
	equipLimit = { burst = 6, perSecond = 2 },
	seenLimit = { burst = 6, perSecond = 2 },
	duplicateShare = 0.5,
	uiSignalLimit = { burst = 8, perSecond = 3 },
	uiSignalsPerVisit = 40,
}

-- 30 tiers of 350 XP: tier 30 needs 10,500 XP, about 10 hours of play. Season 1 starts on Monday 14 December 2026,
-- so it runs while the game is being tested; set the real first Monday before the game goes live.
local pass: PassSettings = {
	firstSeason = { year = 2026, month = 12, day = 14 },
	seasonWeeks = 6,
	tiers = 30,
	tierXp = 350,
	freeCoins = 50,
	premiumCoins = 100,
	seenLimit = { burst = 3, perSecond = 1 },
}

-- The design's quests: together about 3,500 XP over a 6-week season, roughly a third of the pass.
local quests: QuestSettings = {
	daily = {
		{ id = "daily_play", stat = "played", goal = 3, coins = 30, xp = 10 },
		{ id = "daily_ko", stat = "knockOffs", goal = 5, coins = 50, xp = 15 },
		{ id = "daily_win", stat = "wins", goal = 1, coins = 75, xp = 25 },
	},
	weekly = {
		{ id = "weekly_play", stat = "played", goal = 25, coins = 300, xp = 60 },
		{ id = "weekly_ko", stat = "knockOffs", goal = 40, coins = 400, xp = 80 },
		{ id = "weekly_win", stat = "wins", goal = 5, coins = 500, xp = 100 },
	},
	refreshSeconds = 30,
}

local boxes: BoxSettings = {
	odds = { Common = 60, Rare = 28, Epic = 10, Legendary = 2 },
	openLimit = { burst = 2, perSecond = 0.5 },
}

-- Placeholder prices: bigger bundles give more coins per Robux. Every id is 0 until the owner makes the products.
local robux: RobuxSettings = {
	coinBundles = {
		{ id = "coins_1000", coins = 1000, robux = 99, productId = 0 },
		{ id = "coins_3000", coins = 3000, robux = 249, productId = 0 },
		{ id = "coins_8000", coins = 8000, robux = 549, productId = 0 },
		{ id = "coins_20000", coins = 20000, robux = 1199, productId = 0 },
	},
	boost = { factor = 2, seconds = 60 * 60, robux = 99, productId = 0 },
	exclusives = {
		{ item = "glove_galaxy", robux = 499, passId = 0 },
		{ item = "hit_rainbow", robux = 399, passId = 0 },
		{ item = "text_mega", robux = 249, passId = 0 },
	},
	premium = { robux = 399, products = { 0 }, insteadCoins = 5000 },
	receiptsKept = 500,
	boostTickSeconds = 5,
	askTries = 3,
	askRetrySeconds = 3,
}

local leaderboard: LeaderboardSettings = {
	storeName = "WeeklyWins_v1",
	rows = 10,
	refreshSeconds = 60,
}

local idle: IdleSettings = {
	matchesToAfk = 2,
	moveStuds = 6,
	settleSeconds = 2,
	checkSeconds = 1,
}

local data: DataSettings = {
	storeName = "PlayerData_v1",
	studioStoreName = "PlayerData_Studio_v1",
	failedNoticeSeconds = 6,
}

-- Three punches reach 99%, so the third punch is a hit of size 1.0, the first about a third.
local impact: ImpactSettings = {
	fullHitDamage = 99,
	smallestHit = 0.35,
	biggestHit = 2,
	shakeStuds = 0.9,
	shakeSeconds = 0.3,
	shakeExtraSeconds = 0.2,
	zoomDegrees = 5,
	zoomInSeconds = 0.05,
	zoomOutSeconds = 0.3,
	attackerShare = 0.4,
	clashSize = 0.35,
	quietestHit = 0.6,
	loudestHit = 1.3,
}

local effects: EffectSettings = {
	burstStuds = 6,
	burstInSeconds = 0.08,
	burstHoldSeconds = 0.2,
	burstOutSeconds = 0.2,
	flashSeconds = 0.15,
	-- Tried out in Studio on 31 Dec 2026, at 60 frames a second with an internet delay of 0 and 0.1 seconds. Roblox's own
	-- picture of the flight takes over 0.24 seconds after the last move, and joins these without a jump. A longer pop only
	-- made the body hang in the air longer, and then jump (up to 14 studs after a hard punch).
	popSeconds = 0.04,
	popFlightSeconds = 0.065,
	popMostStuds = 5,
	popMostGap = 8,
	pressStuds = 0.5,
	ringStuds = 10,
	ringSeconds = 0.3,
	splashRingStuds = 16,
	splashHeight = 10,
	splashDrops = 40,
	splashSeconds = 1.2,
	splashCooldown = 2,
	comicMediumFrom = 50,
	comicHeavyFrom = 85,
	clashFlashStuds = 3,
	clashFlashSeconds = 0.12,
	clashSparks = 12,
	clashSparkStuds = 0.7,
	clashSparkSpeed = 22,
	clashSparkSeconds = 0.25,
	clashArmsUpDegrees = 195,
	clashArmsOutDegrees = 20,
	clashPoseInSeconds = 0.06,
	clashPoseOutSeconds = 0.15,
}

-- Starting values from the handoff of 29 Dec 2026, changed after watching it in Studio (docs/codex/DECISIONS.md). A body
-- that is punched off falls for about half a second, so at a third of its speed the fall still takes a second and a half.
local knockoutReplay: KnockoutReplaySettings = {
	enabled = true,
	maxHitAge = 1.65,
	historySeconds = 1.15,
	aheadSeconds = 0.8,
	recordStuds = 30,
	sampleHz = 60,
	maxPartsPerBody = 180,
	maxArenaParts = 150,
	maxSampleGap = 0.25,
	minLeadIn = 0.12,
	minFlight = 0.1,
	maxLandingGap = 12,
	maxLandingShare = 0.2,
	hangSpeed = 8,
	hangSeconds = 0.05,
	hangWithin = 0.15,
	flightWithin = 0.6,
	landingWait = 0.7,
	startDelay = 0.25,
	plungeSeconds = 0.45,
	maxPresentation = 3.15,
	leadIn = 0.32,
	leadInSpeed = 0.62,
	holdSeconds = 0.22,
	holdSpeed = 0.02,
	flightSpeed = 0.33,
	slowestSpeed = 0.35,
	splashSeconds = 0.88,
	splashSpeed = 0.4,
	smoothSeconds = 0.09,
	leanDegrees = 58,
	trail = 1,
	trailSeconds = 0.16,
	wipeSeconds = 0.26,
	waveSeconds = 0.28,
	lobbyWait = 1.5,
	guardSeconds = 0.4,
	soundSpeed = 0.62,
	punchView = 40,
	flightView = 47,
	splashView = 45,
	punchTurn = 15,
	punchHeight = 1.4,
	punchRoom = 3,
	punchTall = 9,
	pushIn = 2.5,
	landingAway = 13.5,
	landingHeight = 3,
	landingLook = 4.3,
	puncherShare = 0.6,
	holeHeight = 9,
	kickDegrees = 5,
	kickSeconds = 0.2,
	shakeStuds = 0.3,
	shakeSeconds = 0.35,
	tiltDegrees = 4,
}

local hud: HudSettings = {
	feedSeconds = 5,
	feedLines = 4,
	payoutSeconds = 8,
	toastSeconds = 4,
	toastsAtOnce = 2,
}

-- "Happy Island" (APM Music, free in the Creator Store).
local music: MusicSettings = {
	id = 9043824232,
	volume = 0.35,
	fadeSeconds = 3,
}

return {
	arena = arena,
	tiles = tiles,
	glove = glove,
	damage = damage,
	knockback = knockback,
	knockdown = knockdown,
	ragdoll = ragdoll,
	match = match,
	referee = referee,
	lobby = lobby,
	park = park,
	lobbyActivities = lobbyActivities,
	rewards = rewards,
	friends = friends,
	shop = shop,
	pass = pass,
	quests = quests,
	boxes = boxes,
	robux = robux,
	leaderboard = leaderboard,
	idle = idle,
	data = data,
	impact = impact,
	effects = effects,
	knockoutReplay = knockoutReplay,
	hud = hud,
	music = music,
	dev = dev,
}
