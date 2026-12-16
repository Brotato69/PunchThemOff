# Punch Them Off — Game Design Document

15 dec 2026, Yannick Versteeg

## Overview

Punch Them Off is a standalone Roblox party brawler in which 2 to 8 players punch each other off a floating platform with a spring-loaded boxing glove, and the last player standing wins. The name is a working title; Boing Brawl, Spring Slam and Splash Punch are alternatives.

The game is inspired by the Wii Party minigame Tropical Punch: players stand on a platform over water and extend a boxing glove on a spring to knock each other into the water. Punch Them Off keeps that simple loop and adds a Smash-style damage percentage, so a hit throws a player further the more damage they have taken.

The game is a skill game. Everyone has the same glove, a punch is a commitment (you cannot move while the glove is out), and there are no glove abilities, power-ups or paid advantages at launch. Players earn cosmetics and coins through play and a seasonal Battle Pass, and nothing they unlock or buy changes how the game plays.

Roblox already has similar punch-off games. One called "Punch Off!" also uses spring gloves and had very little traffic when checked on 15 December 2026, so the working title avoids that name. Before the title is locked, the owner checks it in Roblox's own search.

The owner's other game, Bombastic, already has a damage percentage and server-side ragdoll knockback. The agent may borrow and adapt those parts instead of building them from scratch (see Technical rules).

## Key numbers at a glance

Every number below is a starting value and lives in one config file so it can be tuned while playing.

| Item | Starting value |
|---|---|
| Players per match | 2 to 8 |
| Devices | PC, mobile, console |
| Target match length | 60 to 90 seconds |
| Glove reach | 8 studs |
| Glove extend / retract time | 0.25 s / 0.25 s |
| Damage per punch | 33% (three punches reach about 100%) |
| Protection after standing up | 0.5 s |
| Lag forgiveness on hits | 0.1 s |
| Platform size | About 65 studs across, 3 rings |
| Lobby countdown | 15 s |
| Winner name shown | 3 s |

## Players and controls

A match holds 2 to 8 players and starts automatically once at least 2 players are in the server. The game runs on PC, mobile and console with one simple control scheme: move, jump and punch.

Each player uses their own Roblox avatar, Roblox's normal camera, and Roblox's normal walking and jumping. The only game-specific input is the punch button.

| Device | Punch | Move | Jump |
|---|---|---|---|
| PC | Left mouse button, or F | WASD | Space |
| Console | X, or the right trigger | Left thumbstick | Roblox's jump button |
| Mobile | A big punch button on the right of the screen | Roblox's thumbstick | Roblox's jump button, next to the punch button |

There is no sprint, dash, block or aim assist. While the glove is out, the player cannot walk or jump. Everyone has the same glove in play; skins change only how it looks.

## Match flow

A match is one single fight with no rounds. The lobby and the arena sit in the same server, so players never teleport between places.

1. **Lobby.** Players wait together. A 15-second countdown starts once at least 2 players who are not AFK are in the server. There are no bots.
2. **Setup.** Each fighter is placed on one of 8 start spots around the rim of the platform, facing the centre. Movement is locked during a 3-2-1 countdown, which keeps the start fair.
3. **Fight.** After "GO!" everyone punches freely. Tiles fall as the match goes on, so a fight always ends. The target length is 60 to 90 seconds.
4. **Elimination.** A player who touches the water is out and spectates until the match ends.
5. **Winner.** When one player is left, that player wins and their name shows for 3 seconds. There is no other banner, cutscene or rank screen, and each player's coin and XP payout shows as a small pop-up in the lobby.
6. **Back to the lobby.** Everyone returns to the lobby and the next 15-second countdown begins.

A player who joins during a match waits in the lobby. A lobby mini-game for those players is designed later by the owner.

## The glove and hits

A punch is one button press: a spring with a boxing glove shoots out in a straight line in front of the player, then springs back. The player is locked in place for about half a second, so every punch is a commitment that can be punished.

- **Timing and reach.** The glove extends about 8 studs in 0.25 seconds and retracts in 0.25 seconds.
- **No cooldown.** A new punch can start as soon as the glove is back.
- **Locked while out.** The player cannot walk or jump while the glove is extended.
- **No charge, no aim assist.** The glove always goes straight ahead in the direction the avatar faces.
- **Hits count only on the way out.** One punch can hit each player at most once.
- **Same glove for everyone.** It looks like a cartoon coil spring with a boxing glove. Skins change only the look.

### Who decides a hit

The server decides every hit and every fall, because a player's own computer cannot be trusted. A player's own glove shows instantly on their screen, and the hit result follows a moment later. A forgiveness window of about 0.1 seconds covers lag, so a punch that looks like a hit is not lost.

All timing and reach numbers live in the config file so they can be tuned while playing.

## Damage, knockback and ragdoll

A punch adds about 33% damage to the victim, and the more damage a player has, the further a hit throws them. A player takes at most three hits: three punches reach about 100%, and a hit at about 100% throws a player off the platform from almost anywhere. There is no health bar: the water is the only way to be eliminated.

- **Damage percentage.** Every player starts a match at 0%, with no ceiling. The number shows over each player's head and resets for the next match.
- **Every hit ragdolls.** Any hit knocks the victim back and makes the character go limp, with no separate stagger. Damage decides how far they fly.
- **Push strength.** The sideways push grows with damage, and the throw height stays the same, so a damaged player flies further without staying in the air longer. The starting push is about half of Bombastic's outer bomb ring and is tuned while playing.
- **Hits while flying.** A player who is flying or getting up can be hit again, which adds damage and a new push. They cannot punch or move until they are standing.
- **Protection after standing up.** After standing up, a player cannot be hit for about 0.5 seconds, so nobody is chain-hit off the edge without a chance to react.

Bombastic already contains a damage percentage and a server-side ragdoll throw that the agent may borrow and adapt (see Technical rules). In Bombastic the sideways push is multiplied by `1 + sqrt(damage) / 16`. Punch Them Off uses a steeper curve based on the damage after the hit, so the first punches push a little and the punch that reaches about 100% throws far (owner's change, 16 December 2026).

## Arena and falling tiles

The arena is one octagonal platform floating in water, about 65 studs across. It is built from 3 concentric octagon rings of tiles, in the same spirit as Bombastic's hex arena, so the agent can reuse its way of building and removing tiles.

- **Start spots.** There are 8 spots evenly spaced on the outer rim, one per side, each facing the centre. With fewer than 8 players the spots are spread as far apart as possible; with 2 players they stand opposite each other.
- **Water.** Water surrounds the platform. Touching it eliminates the player.
- **Camera.** Roblox's normal camera is used, so the arena needs no fixed viewpoint.
- **Falling tiles.** Tiles fall away while the match runs, so the platform shrinks and every fight ends. The owner decides which tiles fall and when; the arena must therefore be modular, with tiles that can be removed one by one from a simple schedule in the config file.
- **Warning.** A tile that is about to fall gives a short visible and audible warning, so a fall is never a surprise.

Bombastic already has ring-shrinking code behind a switch named `Config.arena.shrinks`, which is off. The agent can read it for how tiles are removed, but the schedule for Punch Them Off is the owner's to design later.

## Elimination, winning and ties

Touching the water eliminates a player, and the last player left wins. The rules are the same as in Bombastic, so the agent can reuse its elimination and kill-credit code.

- **Out means out.** A player who touches the water is eliminated at once and spectates until the match ends. There is no respawn.
- **Last to touch the water wins.** If several players fall in the same moment, they are placed by who touched the water first; the later one places higher. The last of the final two to fall wins.
- **Exact ties.** If two players touch the water at exactly the same time, the winner is decided randomly. There are no shared wins.
- **Credit.** The last player to hit a falling player gets credit for the knock-out, as in Bombastic's damage tag.
- **Leaving or resetting.** A player who leaves the game or resets their character counts as out immediately, and the match continues. If only one player is left, that player wins.
- **AFK.** Idle players are handled like in Bombastic's referee, so they cannot stall the lobby countdown.
- **Spectating.** Eliminated players watch the rest of the fight with Roblox's normal camera, which can follow the remaining fighters.

## Lobby, new players and tutorial

The lobby is where players wait between matches, and the same place teaches new players how to punch.

- **Lobby.** It sits in the same server as the arena. It shows the countdown and how many players are waiting.
- **Joining mid-match.** A player who joins during a fight stays in the lobby until the next match. While waiting they can play a lobby mini-game, which the owner designs later. The agent leaves a clear spot for it and builds nothing else there.
- **Spectating.** Players who were knocked out spectate the fight instead of returning to the lobby at once.
- **Tutorial.** A new player spawns in front of a training dummy. A prompt on screen says to punch it. Punching the dummy is the whole tutorial: it gets knocked back and gets up again. The agent decides the dummy's details.
- **Returning players.** The tutorial shows only to players who have not punched the dummy before, saved the same way as other player data.

Bombastic's bots may be read as a reference for the dummy, but there are no bots in matches at launch.

The lobby also holds the Locker, Shop, Battle Pass and Quests buttons and shows each player's payout pop-up after a match (see Progression, rewards and cosmetics).

## HUD, look, effects and sound

The game looks bright, chunky and cartoonish, with a tropical feel: sunny sky, blue water, wooden or sandy tiles. The screen stays clean so the fight is easy to read.

- **Damage percentage.** The percentage shows over every fighter's head and grows as they take hits.
- **Alive counter.** A small counter shows how many players are still in the match.
- **Kill feed.** A short feed shows who knocked whom into the water.
- **Hit feel.** Screen shake and a small zoom scale with the size of the hit, based on Bombastic's impact rules. A Screen Shake switch in settings turns them off.
- **Effects.** A starburst on hit, a splash when someone lands in the water, and a clear flash on a tile that is about to fall.
- **Sound.** Punch whoosh, "boing" on the spring, hit thud, splash, plus one upbeat tropical music track.

There is no match timer, no fly-in camera, no "Finish!" banner and no rank screen. Nintendo and Wii Party artwork, names, sounds and music must not be copied: all art, names and audio are original.

Coins, XP, the shop and cosmetics are described under Progression, rewards and cosmetics, and the game has one mode, free-for-all. A 1-vs-all mode and teams are possible later.

## Progression, rewards and cosmetics

Players earn coins and XP from every match, spend coins on cosmetics, and climb a free or premium seasonal Battle Pass. Everything they unlock or buy is cosmetic only and never changes how the game plays. All numbers below are starting values that live in config and catalogue files, as in Bombastic.

### Principles

- Cosmetic only: no unlock, purchase or boost gives reach, damage, speed or any other gameplay advantage.
- No trading between players. Boxes exist but are never sold.
- Everyone sees everyone's equipped cosmetics and title during a match. Level and pass tier stay private, in the Locker profile only.
- The server grants every reward, purchase and equip. The client only asks.

### Coins and XP per match

Every player in a match is paid by what they did, using Bombastic's reward rules adapted to this game. A player who leaves mid-match counts as out and is paid at their placement. There is no extra AFK rule.

| Source | Coins |
|---|---|
| Every 10 seconds alive | 5 |
| Each knock-off (the last player who hit the victim before the fall) | 10 |
| Placement bonus | 1st 40, 2nd 20, 3rd 10 |
| First match ever | 50 |
| First match of the day (day changes at 00:00 UTC) | 25 |
| Friend bonus (a friend is in the same server) | 5% on top, coins only |

XP equals the coins above before any bonus, boost or friend bonus. Each line is rounded down on its own, so the payout pop-up in the lobby adds up to its total. Nothing for sale changes the base amounts.

### Battle Pass

The Battle Pass is the only level track. XP from matches and quests fills 100 tiers, and everything claimed is owned forever.

- **Pace.** Each tier costs a flat 100 XP, so tier 100 needs 10,000 XP, about 10 hours of play. This is a starting value to tune from real play.
- **Season.** A season lasts 6 weeks and starts and ends on a Monday at 00:00 UTC. At tier 100 XP stops, and a screen counts down to the next season while coins are still earned.
- **Free and premium tracks.** Both run to tier 100. The free track has fewer rewards and lower rarities. The premium track has more and better ones.
- **Reward density.** Free gives a cosmetic on about every 4th tier. Premium gives one on about every 2nd tier. Tiers without a cosmetic give coins, a box, boost time or a title, and so does any tier where launch cosmetics run out.
- **Rarity spread.** Free is mostly Common and Rare, with an Epic at tiers 50 and 100. Premium is mostly Rare and Epic, with a Legendary at tiers 25, 50, 75 and 100. The premium tier 100 item is the season's best, and premium also gives an instant reward at tier 1.
- **Buying premium.** The price is set later. It is sold as a new developer product each season, because a game pass can only be bought once. Buying premium late unlocks every premium reward for tiers already reached.
- **Buying tiers.** Players can buy tiers with Robux. The price per tier is set later.
- **Delivery.** Rewards are granted the moment they are earned, with a pop-up in the lobby and no claim button. Premium-only rewards go only to players who own that season's premium pass.
- **End of season.** Pass exclusives leave the shop and may only return in a rare reprint season. Tiers start again at 0 in the next season.

### Quests

Quests are in at launch. Daily quests reset at 00:00 UTC, and weekly quests reset every Monday at 00:00 UTC. A missed day costs nothing, and there are no streaks. Together, quests add about 3,500 XP over a 6-week season, roughly a third of the pass.

| Quest | Type | Coins | XP |
|---|---|---|---|
| Play 3 matches | Daily | 30 | 10 |
| Knock off 5 players | Daily | 50 | 15 |
| Win a match | Daily | 75 | 25 |
| Play 25 matches | Weekly | 300 | 60 |
| Knock off 40 players | Weekly | 400 | 80 |
| Win 5 matches | Weekly | 500 | 100 |

Completing the weekly set also gives one box.

### Cosmetics

There are six cosmetic categories. Players pick one item per category in the Locker, and everyone sees them during a match.

| Category | What it changes |
|---|---|
| Glove skin | How the boxing glove looks |
| Spring style | The coil, for example zigzag or candy cane |
| Hit effect | The starburst on a hit |
| Splash effect | The splash when someone falls in the water |
| Comic text set | The word that pops up on a hit, with 3 words for light, medium and heavy hits |
| Title | A name tag next to the player's name |

- **Rarity.** Four tiers: Common (grey), Rare (blue), Epic (purple) and Legendary (gold). Rarity affects price and how flashy the effect is, never gameplay.
- **Comic text.** Each set is a look and three words, such as "POW!", "BAM!" and "WHAM!", drawn as big comic lettering over the impact with a starburst behind it. The lettering and words are original and must not copy any comic or film brand. The slot starts empty, and the sets come from the pass, the coin shop and boxes.
- **Titles.** Titles are earned from milestones (for example 10, 50, 100 and 500 wins, knock-off totals, quest sets and pass tiers). They are never sold.
- **Starting items.** Every player owns one free default per category, except comic text, and has no title equipped.
- **Launch content.** About 28 cosmetics at launch, for example 8 glove skins, 4 spring styles, 5 hit effects, 5 splash effects and 6 comic text sets. The owner adds more later, so the catalogue must make adding an item a one-entry change.

### Coin shop

The coin shop is always open and lists every cosmetic that is not a pass exclusive or Robux-only. A featured row changes weekly, with no countdown pressure on anything else.

| Rarity | Starting price (coins) |
|---|---|
| Common | 200 |
| Rare | 600 |
| Epic | 1,500 |
| Legendary | 4,000 |

About half of the launch cosmetics are unlocked through the pass and boxes, and the rest are sold here. Prices live in the catalogue file, as in Bombastic.

### Boxes

Boxes are earned from weekly quests and Battle Pass tiers only. They are never sold for coins or Robux, so they are not paid random items.

- **Contents.** One cosmetic from the coin-shop pool. Pass exclusives and Robux-only items are never in a box.
- **Odds.** Common 60%, Rare 28%, Epic 10% and Legendary 2%, shown on the opening screen.
- **Duplicates.** An item the player already owns turns into coins worth half its shop price.

### Robux offers

Robux sells coins, boosts and a few cosmetics, and nothing that changes gameplay. Every Robux price is a placeholder, and an offer with product id 0 shows as "coming soon", as in Bombastic.

- **Coin bundles.** Four bundles of 1,000, 3,000, 8,000 and 20,000 coins, with the third marked "Best seller".
- **Boosts.** Three types: 2× coins, 2× XP and 2× both. Each comes in 30-minute, 1-hour and 2-hour lengths. A boost only multiplies its own currency by 2. Buying more of the same type adds time and never raises the multiplier, and there is no cap on how much time a player can hold. The "both" boost adds time to the coins timer and the XP timer.
- **Exclusives.** Three Robux-only cosmetics at launch (a glove skin, a hit effect and a comic text set) at Epic and Legendary rarity. They are sold as game passes, owned forever, and never appear in the coin shop or boxes.
- **Battle Pass.** The premium pass and tier skips, as described above.

### Lobby menu and notifications

The lobby has four buttons: Locker, Shop, Battle Pass and Quests. Each shows a small dot when something is new, claimable or affordable, as Bombastic's shop alerts do. None of them can be opened during a match.

- **Locker.** One slot per category with a live preview of the glove and hit effect. A change is saved and applies from the next match. It also shows the player's profile and stats.
- **Stats and leaderboard.** The game tracks wins, knock-offs and matches played. One lobby leaderboard shows weekly wins and resets every Monday at 00:00 UTC.

### Numbers still to set

These are placeholders until the owner decides: the premium pass price, the price per bought tier, the Robux price of every bundle and boost, the Robux price of the three exclusives, and the Roblox product and game pass ids. The coin and XP numbers above are starting values to tune while playing.

## Technical rules

Punch Them Off is a fresh Roblox project that uses the same tooling, conventions and infrastructure as Bombastic. Bombastic is a reference and a source of parts, not a base to copy: the agent must not rebuild the knockback, ragdoll and damage percentage from scratch, but it also must not paste in bomb-specific code.

Bombastic reference: https://github.com/Brotato69/Bombastic

### Tooling and conventions (as in Bombastic)

- Rojo, Wally and Rokit for project setup and packages.
- Luau in strict mode.
- Vide for UI, Charm and CharmSync for shared state, Remo for remotes, t for validating remote input, Trove for cleanup, and ProfileStore for saved data.
- Jest-Lua tests for pure game rules, such as damage, knockback numbers and winner rules.

### What to borrow from Bombastic

| Need | Where to look in Bombastic |
|---|---|
| Damage percentage and push formula | `src/shared/Game/BombRules.luau` |
| Hit feel (shake and zoom) | `src/shared/Game/ImpactRules.luau` |
| Hits detected from damage changes | `src/shared/Game/HitRules.luau` |
| Server-side throw and recovery | `src/server/Match/Knockback.luau` |
| Death floor, kill credit and tie rules | `src/server/Match/Elimination.luau` |
| Damage and kill credit tag | `DamageTag.luau` |
| Anti-cheat | `RefereeService.luau` |
| Numbers and config | `src/shared/Config.luau` |
| Match states, bots and spectating | Bombastic's match machine and bot code |

For progression, rewards and cosmetics, also read `src/shared/Game/Rewards.luau` (coin payout), `Catalogue.luau` (skins, rarity, coin bundles and boost offers), `ShopOrder.luau`, `ShopAlerts.luau`, `BuyConfirm.luau`, `BoostRules.luau`, `FriendBonus.luau`, and `PlayerProfile.luau` with `ProfileView.luau` (saved data and profile). Bombastic's boost hold limit is not used here, because boost time has no cap.

### What must be built new

- **Punch source.** Bombastic's damage comes from bombs, so the punch (a spring and glove that hits in a line) is new.
- **Fast hits.** Bombastic's ragdoll cycle (throw, settle, stand up) is slow for rapid hits. The punch version must allow a player who is already flying to be hit again, and gives about 0.5 seconds of protection after standing up.
- The octagon arena and its falling tiles.
- The glove, spring and punch button on all three device types.

### Rules for the build

- The server is the only authority on hits, damage, knockback and falls. The client sends only that a punch was pressed.
- The local player's glove shows on their own screen at once; the hit result follows from the server.
- Every tunable number lives in one config file, as in Bombastic.
- The arena is modular so tiles can be added, removed and scheduled without changing the match code.
- Bombastic's own spec says its knockback is untested on slow connections, so the agent tests punches with simulated lag.

## Build order

The agent builds in six stages, in this order. After each stage the owner tests the game in Roblox Studio before the next one starts.

1. **Arena.** The octagon platform, the 8 start spots and the water. Walking off the edge eliminates the player.
2. **Glove.** The punch button on all devices, the spring and glove animation, and server-side hit detection.
3. **Damage and knockback.** Damage percentage and ragdoll knockback, borrowed from Bombastic and adapted for punches.
4. **Lobby and match flow.** Lobby, 15-second countdown, 3-2-1, fight, winner name, return to the lobby, plus elimination, ties and the tutorial dummy.
5. **Falling tiles.** The modular tile removal, with a placeholder schedule the owner replaces later.
6. **HUD, effects and sound.** Damage numbers, alive counter, kill feed, hit shake, effects, sounds and music.

The progression systems are built after stage 6, in four more stages that the owner also tests after each one:

- **Stage 7: Data and payouts.** Saved player data, the coin and XP payout after each match, and the payout pop-up.
- **Stage 8: Locker and shop.** The cosmetic catalogue, the six categories, the Locker, the coin shop, equipping, and everyone seeing equipped cosmetics, including the comic text on hits.
- **Stage 9: Battle Pass and quests.** Seasons, the free and premium tracks, quests, boxes and titles.
- **Stage 10: Robux offers.** Coin bundles, boosts, the premium pass, tier skips and the three exclusives, with "coming soon" until the product ids exist.

## Open items and assumptions

These items are not decided yet. The agent builds a placeholder where needed and does not guess a final answer.

| Item | Who decides | Status |
|---|---|---|
| Which tiles fall and when | Owner | Open; placeholder schedule at stage 5 |
| Lobby mini-game for waiting players | Owner | Open; the agent leaves a spot |
| Cosmetics and glove skins | Owner | Owner makes the art and content; about 28 at launch, more added later |
| Bombastic GitHub link | Owner | Added in Technical rules |
| Final game name | Owner | Working title; check Roblox search first |
| Tutorial dummy details | Agent | Agent decides within the rules above |

### Assumptions

- Glove reach is 8 studs. The original Wii Party minigame has a longer reach, so this may need tuning.
- No bots at launch. Bombastic's bots are a reference for later.
- The starting numbers (33% per punch, the push curve, 0.5 s protection) are guesses to tune while playing.
- The match length of 60 to 90 seconds depends on the tile schedule the owner designs.
- Roblox's normal walking speed and jump are used. Bombastic's walk speed 20 and jump height 7.2 are only a reference.
- The game copies no Nintendo or Wii Party branding, art, names or audio.
- The progression numbers (5 coins per 10 seconds alive, 10 per knock-off, 100 XP per tier, shop prices, quest rewards) are starting values to tune while playing.
- Tier 100 in about 10 hours of play is a target, and the real pace is checked after the first season.
- Boxes are never sold, so they are not paid random items. If boxes are ever sold, Roblox's rules on shown odds and restricted countries apply and the design must be revisited first.
