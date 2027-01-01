# Punch Them Off — Game Design Document

15 dec 2026, Yannick Versteeg. Updated 17 Dec 2026 with the changes from an outside review that the owner approved, 28 Dec 2026 with the owner's new lobby, first minutes and starting rewards ([the handoff](codex/RETENTION-HANDOFF.md)) and the owner's simpler menus and shop ([the handoff](codex/UI-SHOP-UPDATE.md)), 31 Dec 2026 (a hit shows the moment the glove touches somebody), and 1 Jan 2027 with the owner's knockout replay ([how it works](codex/KNOCKOUT-REPLAY.md)).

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
| Extra lock after a missed punch | 0.2 s |
| Damage per punch | 33% (three punches reach about 100%) |
| First punch throws | About 10 studs |
| Follow-up hits on a knocked-down player | Only in the first 1 s of the knockdown |
| Protection after standing up | 0.5 s |
| Lag forgiveness on hits | 0.1 s |
| Hop back after a glove clash | About 2.5 studs back and 1.5 up in 0.35 s |
| Platform size | About 65 studs across, 3 rings |
| Tiles start falling | After 25 s |
| Lobby countdown | 10 s |
| Winner name shown | 3 s |
| Knockout replay | 3.15 s at most |
| Lobby island | 64 × 44 studs |
| Punch-a-Pop round | 20 s |

## Players and controls

A match holds 2 to 8 players and starts automatically once at least 2 players are in the server. The game runs on PC, mobile and console with one simple control scheme: move, jump and punch.

Each player uses their own Roblox avatar, Roblox's normal camera, and Roblox's normal walking and jumping. The only game-specific input is the punch button.

| Device | Punch | Move | Jump |
|---|---|---|---|
| PC | Left mouse button, or F | WASD | Space |
| Console | X, or the right trigger | Left thumbstick | Roblox's jump button |
| Mobile | A big punch button on the right of the screen | Roblox's thumbstick | Roblox's jump button, next to the punch button |

There is no sprint, dash, block or aim assist, and no second attack button. While the glove is out, the player cannot walk or jump. Everyone has the same glove in play; skins change only how it looks. Players keep the avatar they chose, and a punch hits its real head, body, arms and legs, so a small avatar is a little harder to hit and a large one a little easier (owner's decision, 23 December 2026).

## Match flow

A match is one single fight with no rounds. The lobby and the arena sit in the same server, so players never teleport between places.

1. **Lobby.** Players wait together. A 10-second countdown starts once at least 2 players who are not AFK are in the server. There are no bots in matches; the practice dummies in the lobby never fight.
2. **Setup.** Each fighter is placed on one of 8 start spots around the rim of the platform, facing the centre. Movement is locked during a 3-2-1 countdown, which keeps the start fair.
3. **Fight.** After "GO!" everyone punches freely. From 25 seconds, tiles fall in announced sections, so a fight always ends. The target length is 60 to 90 seconds.
4. **Elimination.** A player who touches the water is out. Somebody who was punched in first sees that again in slow motion (see Knockout replay), and then stands in the lobby, unless they choose to watch the match. Everyone else who is out watches the rest of the fight, or goes back to the lobby and plays Punch-a-Pop.
5. **Winner.** When one player is left, that player wins and their name shows for 3 seconds. There is no other banner, cutscene or rank screen, and each player's coin and XP payout shows as a small pop-up in the lobby.
6. **Back to the lobby.** Everyone returns to the lobby and the next 10-second countdown begins.

A player who joins during a match waits in the lobby, where they can play Punch-a-Pop (see Lobby, new players and tutorial).

## The glove and hits

A punch is one button press: a spring with a boxing glove shoots out in a straight line in front of the player, then springs back. The player is locked in place for about half a second, so every punch is a commitment that can be punished.

- **Timing and reach.** The glove extends about 8 studs in 0.25 seconds and retracts in 0.25 seconds.
- **No cooldown after a hit.** A new punch can start as soon as the glove is back.
- **Missing costs a moment.** A punch that hits nobody keeps the player locked about 0.2 seconds longer. Timing a punch beats pressing the button over and over, and a player who baits a miss can step in and punish it.
- **Locked while out.** The player cannot walk or jump while the glove is extended.
- **No charge, no aim assist.** The glove always goes straight ahead in the direction the avatar faced when the punch started. Turning while the glove is out does not sweep it sideways.
- **Hits count only on the way out.** One punch can hit each player at most once.
- **Same glove for everyone.** It looks like a cartoon coil spring with a boxing glove. Skins change only the look: the glove's size and reach are the same for every avatar. Each avatar holds it in front of its own chest, and only a very tall avatar holds it lower than that, so its punches do not fly over a small player's head.
- **Hits follow the real body.** A punch hits where a player's head, torso, arms and legs really are, whatever the size or shape of the avatar (owner's decision, 23 December 2026; before, every body was hit as the same standard size). Hats, hair, wings and other accessories never take a hit, and there is no bonus or penalty for size.

### Who decides a hit

The server decides every hit and every fall, because a player's own computer cannot be trusted. A player's own glove shows instantly on their screen, and so does a hit: the moment the glove touches somebody there, the screen gives the burst, the white flash and the thud, and the glove stops against that body (owner's decision, 29 December 2026). The server's word comes 0.05 to 0.15 seconds later, and only then does the body fly off and the damage go up. If the server says that the punch met another glove, or was stopped, the screen takes the hit back. A forgiveness window of about 0.1 seconds covers lag, so a punch that looks like a hit is not lost. The server sees a moving player a moment late, so it works out by itself where a player really stood and which way they faced when they pressed; their computer only says that punch was pressed (23 December 2026). Since 31 December 2026 it does so at once, also right after a turn, by following which way they steer. A punch the server refuses or ends springs back at once, and its player can move again. When two players punch each other at the same moment and their gloves meet, the punches end in a glove clash (below); gloves that miss each other still hit both bodies. Punches at the same moment are tested with simulated lag.

All timing and reach numbers live in the config file so they can be tuned while playing.

### Glove clash

When two gloves on their way out touch, both punches end in a clash (owner's design note, 22 December 2026): nobody takes damage, both gloves spring straight back, and both players make a small startled hop backwards with their arms up. Before this, gloves passed through each other and both bodies were hit.

- **When gloves touch.** Both gloves must be on their way out; who pressed first does not matter. The touch zone is the glove's own size (1 stud), so the two glove middles must be within about 2 studs. The same 0.1-second lag forgiveness as for hits applies.
- **One glove going out.** A glove that is held or springing back is ignored, and the puncher hits the body as usual.
- **Gloves that pass.** Gloves that slide past each other without touching hit the bodies behind them as before, so two slightly sideways players still trade hits.
- **Whatever is touched first decides.** If a glove reaches a body before it touches another glove, the body hit counts and the other punch is cancelled. When both happen in the same moment, the body counts first. A glove that hit someone is still on its way out, so it can still clash with a glove it meets further on; the hit it made stands.
- **Several gloves.** If one glove touches several gloves on their way out, every player involved clashes. The rest punch normally.
- **The hop.** About 2.5 studs back and 1.5 studs up in about 0.35 seconds, flat and straight away from the middle of the clash, the same for everyone. The player keeps facing the clash and lands standing. The hop does not stop at the edge: hopping into the water is out.
- **The pose.** Arms thrown up above the head and slightly back ("whoa!"), held only for the hop and lowered on landing. Code makes the pose (not Roblox's cheer emote); a hand-made animation can replace it later.
- **After the clash.** There is no miss lock: the player can punch again once their glove is back and they have landed, whichever is later. A hopping player can still be hit: the hit gives damage and the ragdoll as usual and ends the hop. Clashes can happen again and again.
- **Credit.** If a player falls in the water within the usual 6 seconds after a clash, the player whose glove met theirs gets the knock-off and its rewards (coins, quest progress, titles). A later hit by someone else takes the credit over.
- **Look and sound.** A plain white spark where the gloves met, a metal clank with the usual boing, and a small screen shake for each player in the clash, which the Screen Shake switch turns off. No comic word and no cosmetic effects. A surprised "ahh" sound can be added later.
- **No reward.** A clash earns no coins, XP or quest progress; it is only counted in the analytics. The training dummy has no glove, so it never clashes. Test fighters follow the same rules as players.

## Damage, knockback and ragdoll

A punch adds about 33% damage to the victim, and the more damage a player has, the further a hit throws them. A player takes at most three hits: three punches reach about 100%, and a hit at about 100% throws a player off the platform from almost anywhere. There is no health bar (Roblox's own is switched off): the water is the only way to be eliminated.

- **Damage percentage.** Every player starts a match at 0%, with no ceiling. The number shows over each player's head and resets for the next match.
- **Every hit ragdolls.** Any hit knocks the victim back and makes the character go limp, with no separate stagger. Damage decides how far they fly.
- **Push strength.** The sideways push grows with damage, and the throw height stays the same, so a damaged player flies further without staying in the air longer. Even the first punch feels powerful: it throws a player about 10 studs, so standing near the edge is dangerous at any damage.
- **Hits while flying.** A player who is flying or getting up can be hit again, which adds damage and a new push, so a well-timed follow-up makes a fun combo. They cannot punch or move until they are standing.
- **No endless knockdowns.** Follow-up hits only land in the first second of a knockdown. After that the player cannot be hit until they have stood up and their protection is over, so a group cannot keep someone on the floor without a chance to fight back.
- **Protection after standing up.** After standing up, a player cannot be hit for about 0.5 seconds, so nobody is chain-hit off the edge without a chance to react.

Bombastic already contains a damage percentage and a server-side ragdoll throw that the agent may borrow and adapt (see Technical rules). In Bombastic the sideways push is multiplied by `1 + sqrt(damage) / 16`. Punch Them Off uses a steeper curve based on the damage after the hit (owner's change, 16 December 2026): the first punch throws about 10 studs, the second still leaves a player on the platform when they start from the middle, and the punch that reaches about 100% throws far. The distances are tuned in Studio, not taken from Bombastic.

## Arena and falling tiles

The arena is one octagonal platform floating in water, about 65 studs across. It is built from 3 concentric octagon rings of tiles, in the same spirit as Bombastic's hex arena, so the agent can reuse its way of building and removing tiles.

- **Start spots.** There are 8 spots evenly spaced on the outer rim, one per side, each facing the centre. With fewer than 8 players the spots are spread as far apart as possible; with 2 players they stand opposite each other.
- **Water.** Water surrounds the platform. Touching it eliminates the player. Nobody can hang on the edge or climb back up; only a player who is barely over it can still step back (23 December 2026).
- **Camera.** Roblox's normal camera is used, so the arena needs no fixed viewpoint.
- **Falling tiles.** Tiles fall away while the match runs, so the platform shrinks and every fight ends. The arena is modular, with tiles that can be removed one by one from a simple schedule in the config file.
- **Sections, not whole rings.** Tiles fall in small sections of neighbouring tiles, never a whole ring at once. Players can use a collapsing section: corner an opponent on it, or push them toward it.
- **Warning.** A section that is about to fall flashes, shakes and plays a warning sound about 3 seconds before it drops, so a fall is never a surprise.

The starting schedule has three parts. The timings are starting values, tuned while playing.

| Part | When | What falls |
|---|---|---|
| Opening | 0 to 25 s | Nothing |
| Midgame | 25 to 55 s | The outer ring, in 4 sections of 2 neighbouring tiles, one section about every 7.5 s |
| Final duel | From 55 s | The middle ring in the same way, then the centre pieces one at a time until none are left |

The order of the sections is random each match, so nobody can learn one safe spot. Bombastic already has ring-shrinking code behind a switch named `Config.arena.shrinks`, which is off; the agent can read it for how tiles are removed.

## Elimination, winning and ties

Touching the water eliminates a player, and the last player left wins. The rules are the same as in Bombastic, so the agent can reuse its elimination and kill-credit code.

- **Out means out.** A player who touches the water is eliminated at once. There is no respawn in the match.
- **Last to touch the water wins.** If several players fall in the same moment, they are placed by who touched the water first; the later one places higher. The last of the final two to fall wins.
- **Exact ties are a draw.** If the last players touch the water at exactly the same time, the match is a draw: "Draw!" shows, nobody gets the win, and they share second place. A winner is never picked at random.
- **Credit.** The last player to hit a falling player gets credit for the knock-out, as in Bombastic's damage tag.
- **Leaving or resetting.** A player who leaves the game or resets their character counts as out immediately, and the match continues. If only one player is left, that player wins.
- **AFK.** Idle players are handled like in Bombastic's referee, so they cannot stall the lobby countdown.
- **Watch or go back.** Eliminated players watch the rest of the fight with Roblox's normal camera, which can follow the remaining fighters. A Back to lobby button takes them to the lobby instead, to play Punch-a-Pop until the next match. After a knockout replay it is the other way round: the player goes back to the lobby, unless they pressed Watch match.

### Knockout replay

A player who is punched into the water sees it again right after: a short film in slow motion, on their own screen only (owner's decision, 30 December 2026). Everyone else plays on at normal speed and notices nothing of it.

- **What it shows.** First the punch that did it, from the side: both players as they really look, with their own gloves and cosmetics. At the hit the picture almost stands still, with the puncher's own hit effect and comic word. Then the camera follows the player through the air and ends low over the water, with the puncher still on the platform in the background, for a big splash in the player's own splash effect.
- **When there is one.** Only when a punch throws a player straight into the water: at most 1.65 seconds ago, while they are still down from it. Not after walking off, a reset, a falling tile or a glove clash. One a match at most.
- **How long.** 3.15 seconds at most. It starts about half a second after the fall, so the player first sees their own splash for a moment.
- **Skip and Watch match.** Skip goes straight to the lobby. Watch match shows the fight that is still going on, with Back to lobby as always; once the match is decided that button is gone. Somebody who presses nothing stands in the lobby when the film is over. A line at the top says who did it, and who won if that punch decided the match, because the film lies over the winner's name.
- **It never holds anything up.** The next match goes first: the film runs a little faster or stops when everyone goes back to the lobby. It gives and takes no coins, wins or credit.
- **Only what really happened.** A player's own screen remembers the last second of the fight, and the film is made of that. When it did not see the punch, the puncher or the splash well enough, there is no film, and the player watches the fight. One thing is film style: in the air the body leans back and its arms and legs swing behind it, while in the fight it flies off as stiff as it stood.
- **Settings.** With Screen Shake off, the picture stays straight and calm, without the flash and the lines. With Sound Effects off, the film is silent. The fight is heard softly meanwhile.

## Lobby, new players and tutorial

The lobby is where players wait between matches, and the same place teaches new players how to punch.

The owner's picture of it is the [Glove Bay concept](codex/reference/Glove-Bay-Lobby-Concept.png) of 28 December 2026. The game builds the island after it when a server starts; the [building instructions](codex/LOBBY-ART-BUILD.md) say how, and what may not change. The picture sets the look. Its ropes around the arena, its names and its scores are only examples.

- **Lobby.** It sits in the same server as the arena: an island of 64 × 44 studs. The whole left half is Punch-a-Pop. On the right are the spawn, the training dummies, the hopping dummies and the weekly wins sign. The screen shows the countdown and how many players are waiting.
- **Decorations.** Palms, flowers, flags, rocks and signs stand at the edges, out of the way. Nobody can stand on them, bump into them or punch them, and what comes between a player and their camera turns see-through.
- **Joining mid-match.** A player who joins during a fight stays in the lobby until the next match, and can play Punch-a-Pop meanwhile.
- **Knocked out.** A player who was punched into the water comes back here after their replay. Everyone who is out can also watch the rest of the fight, or press Back to lobby and play Punch-a-Pop.
- **Tutorial.** A new player starts right in front of a training dummy of their own, with the camera over their shoulder. Three punches bring it to 33%, 66% and 99%, which a sign beside it counts, and the third one throws it into the sea. That is the whole tutorial, and it pays 25 coins, once. Nobody else can hit that dummy. A match goes first: whoever is not done yet gets a fresh dummy after it. The shop and the other menus wait until the tutorial is done or that first match is over (see Lobby menu and notifications).
- **Returning players.** The tutorial shows only to players who have not finished it before, saved the same way as other player data.

Bombastic's bots may be read as a reference for the dummy, but there are no bots in matches at launch.

### Punch-a-Pop

Punch-a-Pop is the lobby mini-game, part of the launch. It means the game is playable at once, even for a player alone in a server, and gives knocked-out players something to do while the fight finishes. It took the place of Punch Park, with its moving targets and start button, on 28 December 2026.

- **Holes and pops.** There are 24 holes, in 4 columns and 6 rows, for everyone together. Red pops come up out of random holes for 2.2 seconds, and about one in eight is golden. There are 5 at a time for one player and 2 more for every other player, up to all 24.
- **Rounds.** Walking into the field starts a player's own round of 20 seconds; there is no button. Stepping out and back in does not start it anew. Whoever is still there 3 seconds after a round gets the next one. (After a round without a single point it waits until the player moves or punches, so nobody plays on while they are away.)
- **Points.** A red pop gives 1 point and a golden one 3. Only the first glove that reaches a pop gets its points.
- **Scores.** The best score is saved as the player's personal best, and the sign shows the best scores of the players in the server.
- **Matches go first.** When a player's match starts, or when they leave, their round ends and pays what they scored.

### Hopping dummies

Four practice dummies hop around on the right half of the island, out of each other's way. They never punch back. Whoever knocks one into the water gets 2 coins, and a new one comes about 2 seconds later.

Every 2 to 3.5 minutes one of them is golden, for 45 seconds at most. When it is knocked into the water, everyone who hit it in the last 25 seconds gets 10 coins, and whoever knocked it in gets 15 more. If nobody manages it, it leaves and pays nothing.

### Lobby rewards

Punch-a-Pop pays 1 coin for every 3 points, at most 5 a round. Punch-a-Pop and the hopping dummies together pay at most 75 coins a day (the day changes at 00:00 UTC), so matches stay the main way to earn. The 25 coins of the tutorial come on top of that.

Nothing in the lobby counts toward wins, knock-offs, matches played, quests or the Battle Pass, and players in the lobby still cannot hit each other. The agent decides the details of the holes, the dummies and the signs within these rules.

The lobby also holds the Shop, Locker and Rewards buttons (see Lobby menu and notifications) and shows each player's payout pop-up after a match (see Coins and XP per match).

## HUD, look, effects and sound

The game has an animated, tropical comic-book sports look: bright water, a sunny sky, sandy tiles, bold colours, oversized gloves with a springy animation, big comic lettering and shockwaves on impacts, and big splashes when someone lands in the water. It is playful, not realistic boxing, and recognisable in a thumbnail. The screen stays clean so the fight is easy to read.

- **Damage percentage.** The percentage shows over every fighter's head and grows as they take hits.
- **Alive counter.** A small counter shows how many players are still in the match.
- **Kill feed.** A short feed shows who knocked whom into the water. It stands on the right, a little lower than the big words in the middle, so it never covers the winner's name. On a phone the thumbs need that side: there it stands in the top right corner, with two lines at most.
- **Hit feel.** Screen shake and a small zoom scale with the size of the hit, based on Bombastic's impact rules. A Screen Shake switch in settings turns them off.
- **Effects.** A comic starburst and shockwave on hit (bigger for bigger hits), a big splash when someone lands in the water, and a clear flash and shake on tiles that are about to fall.
- **Sound.** Punch whoosh, "boing" on the spring, hit thud, splash, plus one upbeat tropical music track.

There is no match timer, no fly-in camera, no "Finish!" banner and no rank screen. (The knockout replay is the only film there is, and only the player it is about sees it.) Nintendo and Wii Party artwork, names, sounds and music must not be copied: all art, names and audio are original. Ice, special gloves and power-ups are not added: the game's identity is pure skill.

Coins, XP, the shop and cosmetics are described under Progression, rewards and cosmetics, and the game has one mode, free-for-all. A 1-vs-all mode and teams are possible later.

## Progression, rewards and cosmetics

Players earn coins and XP from every match, spend coins on cosmetics, and climb a free or premium seasonal Battle Pass. Everything they unlock or buy is cosmetic only and never changes how the game plays. All numbers below are starting values that live in config and catalogue files, as in Bombastic.

### Principles

- Cosmetic only: no unlock, purchase or boost gives reach, damage, speed or any other gameplay advantage.
- No trading between players. Boxes exist but are never sold.
- Everyone sees everyone's equipped cosmetics and title during a match. Level and pass tier stay private, in the Locker profile only.
- The server grants every reward, purchase and equip. The client only asks.

### Coins and XP per match

Every player in a match is paid by what they did, using Bombastic's reward rules adapted to this game. A player who leaves mid-match counts as out and is paid at their placement. Every fighter who takes part gets a small fixed reward, so weaker players still earn something every match. There is no extra AFK rule beyond that.

| Source | Coins | Counts for XP |
|---|---|---|
| Taking part (walked or punched during the fight) | 15 | Only 5 of them |
| Every 10 seconds alive | 5 | Yes |
| Each knock-off (the last player who hit the victim before the fall) | 10 | Yes |
| Placement bonus | 1st 40, 2nd 20, 3rd 10 | Yes |
| First match ever | 50 | No |
| First match of the day (day changes at 00:00 UTC) | 25 | No |
| Friend bonus (a friend is in the same server) | 5% on top | No |

XP equals the coins from the lines marked Yes, plus 5 for taking part. The one-time bonuses, the friend bonus and boosts add coins only. In a draw, the players who drew all get the second-place bonus. Each line is rounded down on its own, so the payout pop-up in the lobby adds up to its total. Nothing for sale changes the base amounts.

The pop-up also says how the match went (the place, the seconds alive, the punches that hit and the knock-offs), and which item from the shop the player can buy now or is saving for (28 December 2026). It goes away by itself and never holds up the next match. It stands on the right, and on a phone at the bottom, between the menu buttons and the PUNCH button. While a window is open it waits.

### Battle Pass

The Battle Pass is the only level track. XP from matches and quests fills 30 tiers, and everything claimed is owned forever. The first pass is deliberately small: fewer rewards that each feel worth having, instead of a long track of filler. It can grow once players show they like progressing through it.

- **Pace.** Each tier costs a flat 350 XP, so tier 30 needs 10,500 XP, about 10 hours of play. This is a starting value to tune from real play.
- **Season.** A season lasts 6 weeks and starts and ends on a Monday at 00:00 UTC. At tier 30 XP stops, and a screen counts down to the next season while coins are still earned.
- **Free and premium tracks.** Both run to tier 30. The free track has fewer rewards and lower rarities. The premium track has more and better ones.
- **Reward density.** Free gives a cosmetic on every 5th tier (6 in all). Premium gives one on every 2nd tier (15 in all). Tiers without a cosmetic give coins or a title.
- **Rarity spread.** Free is mostly Common and Rare, with an Epic at tiers 15 and 30. Premium is mostly Rare and Epic, with a Legendary at tiers 15 and 30. The premium tier 30 item is the season's best, and premium also gives an instant reward at tier 1.
- **Known rewards only.** Every pass reward is a known item, coins or a title. The pass never gives boxes, because premium is bought with Robux.
- **Buying premium.** The price is set later. It is sold as a new developer product each season, because a game pass can only be bought once. Buying premium late unlocks every premium reward for tiers already reached.
- **No tier skips at launch.** Buying tiers with Robux may come later, once it is clear what players value.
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

The shop has its own tropical window, after the owner's Glove Bay design of 24 December 2026. Since the owner's update of 28 December 2026 it has three tabs instead of seven:

| Tab | What is on it |
|---|---|
| Featured | This week's three picks. The shop opens here |
| Cosmetics | Everything sold for coins on one page that scrolls, category by category. A filter narrows it to one category |
| Robux | The coin bundles, the coin boost and the three exclusives |

- **Cards.** Every item has a card with its picture, its name, its rarity and its price, or "Owned" or "Equipped". The whole card is one button that opens the item. Nothing is bought from a card.
- **The item's window.** A small window over the shop shows the item moving: a glove turns and punches, a spring stretches, an effect bursts, water splashes, and a comic text set shows its three words. Only here is the button that buys the item or puts it on.
- **Buying.** The button says "Buy" with the price, "Equip" or "Equipped". While the player is short of coins it is grey, and the window says how many are missing. A purchase of 1,500 coins or more asks first and shows how many coins are left after it. A small window takes no presses until the player has stopped pressing for a moment, so a double click never buys anything by accident.
- **Coin bundles and the boost** have their price on their card, because Roblox itself asks before it takes any Robux.
- **Honest.** No countdowns, no fake discounts and no claims about popularity.
- **Phones.** The tabs lie in a strip under the title with the filter beside them, and the cards are lower and wider. The touch buttons for walking, jumping and punching make room while a lobby window is open.

### Boxes

Boxes are earned only by completing the weekly quests, which cannot be bought or skipped. They are never sold for coins or Robux and never come from anything bought with Robux (such as the premium pass), so they are not paid random items, not even indirectly.

- **Contents.** One cosmetic from the coin-shop pool. Pass exclusives and Robux-only items are never in a box.
- **Odds.** Common 60%, Rare 28%, Epic 10% and Legendary 2%, shown on the opening screen.
- **Duplicates.** An item the player already owns turns into coins worth half its shop price.

### Robux offers

Robux sells coins, a boost, the premium pass and a few cosmetics, and nothing that changes gameplay. The launch keeps the list short, and more offers are added once it is clear what players value. Every Robux price is a placeholder, and an offer with product id 0 shows as "coming soon", as in Bombastic.

- **Coin bundles.** Four bundles of 1,000, 3,000, 8,000 and 20,000 coins. (No bundle is marked "Best seller": the shop design of 24 December 2026 makes no claims about popularity that are not proven.)
- **Coin boost.** One boost at launch: 2× coins for 1 hour. Buying it again adds an hour and never raises the multiplier, and there is no cap on how much time a player can hold. XP boosts and other lengths may come later.
- **Exclusives.** Three Robux-only cosmetics at launch (a glove skin, a hit effect and a comic text set) at Epic and Legendary rarity, made to a high standard. They are sold as game passes, owned forever, and never appear in the coin shop or boxes.
- **Battle Pass.** The premium pass, as described above. No tier skips at launch.

### Lobby menu and notifications

The lobby has three buttons: Shop, Locker and Rewards, with a small gear for the settings under them (owner's update, 28 December 2026; before that there were six buttons of the same size). Rewards opens a small window with two choices, the Battle Pass and the Quests. The Locker and Rewards show a small dot when there is something new or a box to open. The Shop has none: having enough coins for something is no news.

What is on the screen depends on what the player is doing:

| The player | On the screen |
|---|---|
| Is new: the tutorial is not done, and no match yet on this visit | The three-punch prompt, the coins, the banner, Sit out and the gear. No menus |
| Is in the lobby | Shop, Locker, Rewards and the gear, the coins with any friend bonus or boost, the banner and Sit out |
| Plays Punch-a-Pop | The score and the timer (on a phone in the corner of the coins, so nothing lies over the pops), the banner once a match is coming, and the gear. The menus and the coins hide, also in the short pause between two rounds |
| Is in a fight | What the fight needs, and the gear |
| Was just punched into the water | The knockout replay over all of it, with Skip and Watch match |
| Is out and watches | The arrows to switch, Back to lobby and the gear. On a phone the stick, jump and PUNCH are gone |

None of the lobby's windows can be opened during a player's match, and every window closes when it starts. Only the settings can be opened again during the fight. A press on a window never throws a punch behind it, and a controller's selection stays inside the window that is open.

- **New players.** The menus come after the third punch of the tutorial, or after the first match when that came first. In that second case it counts for this visit only: the tutorial stays unfinished and pays nothing until the player does it.
- **Sit out.** A small switch at the top takes a player out of the matches. It then says "AFK: Play", to join again.
- **Locker.** One slot per category with a live preview of the glove and hit effect. A change is saved and applies from the next match. It also shows the player's profile and stats.
- **Stats and leaderboard.** The game tracks wins, knock-offs and matches played. One lobby leaderboard shows weekly wins and resets every Monday at 00:00 UTC.

### Numbers still to set

These are placeholders until the owner decides: the premium pass price, the Robux price of every bundle and of the boost, the Robux price of the three exclusives, and the Roblox product and game pass ids. The coin and XP numbers above are starting values to tune while playing.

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
- The local player's glove shows on their own screen at once, and so does the bang of a hit, the moment the glove touches somebody. What the hit does (the throw, the damage) follows from the server.
- Every tunable number lives in one config file, as in Bombastic.
- The knockout replay only shows what happened, on the screen of the player it happened to. The server tells that screen that a punch threw its player into the water; the rest comes from what the screen saw itself. It never moves a real body, the game's camera or its clock, and it can be switched off with one setting (1 January 2027).
- The arena is modular so tiles can be added, removed and scheduled without changing the match code.
- Bombastic's own spec says its knockback is untested on slow connections, so the agent tests punches with simulated lag, including two players punching each other at the same moment.
- A body is hit where its real head, torso, arms and legs are, as the server sees them (owner's decision, 23 December 2026). Avatars are never resized, and there are no size-based bonuses.
- Mobile controls (punching, turning and moving together) are tested in Studio's device simulator by the agent, and on real phones by the owner.
- From launch, the game records analytics with Roblox's own analytics: match length, missed punches, players leaving early, knock-offs and how many matches players play in a row. Since 28 December 2026 also how each visit goes, from joining to the first fight and on to the second, how long every step takes, what players do in the lobby, and which parts of the shop they look at.
- Bombastic's architecture, UI parts, saving and general match code are reused, but the combat (glove, hits, knockdowns) is built for this game.

## Build order

The agent builds in six game stages, in this order. Since 16 December 2026 the agent builds and tests every stage itself, and the owner reviews everything at the end.

1. **Arena.** The octagon platform, the 8 start spots and the water. Walking off the edge eliminates the player.
2. **Glove.** The punch button on all devices, the spring and glove animation, and server-side hit detection.
3. **Damage and knockback.** Damage percentage and ragdoll knockback, borrowed from Bombastic and adapted for punches.
4. **Lobby and match flow.** Lobby, 10-second countdown, 3-2-1, fight, winner name, return to the lobby, plus elimination, ties, the tutorial dummy, watching or going back to the lobby, and Punch Park.
5. **Falling tiles.** The modular tile removal, with the three-part schedule in announced sections.
6. **HUD, effects and sound.** Damage numbers, alive counter, kill feed, hit shake, effects, sounds and music, in the tropical comic-book style.

The 17 December review changes the combat of stages 2 and 3 (missed punches, the fixed punch direction, the same hitbox for everyone, a stronger first punch and no endless knockdowns). These changes are built together with stage 4. The same hitbox for everyone was replaced by hits on the avatar's real body on 23 December.

After stage 6 the game is complete without progression. A closed playtest with friends fits here, to see whether people keep playing by themselves; the owner decides when to run it. The progression systems are built after stage 6, in four more stages:

- **Stage 7: Data and payouts.** Saved player data, the coin and XP payout after each match, the payout pop-up, Punch Park's coins, and analytics.
- **Stage 8: Locker and shop.** The cosmetic catalogue, the six categories, the Locker, the coin shop, equipping, and everyone seeing equipped cosmetics, including the comic text on hits.
- **Stage 9: Battle Pass and quests.** Seasons, the 30-tier free and premium tracks, quests, boxes from weekly quests, and titles.
- **Stage 10: Robux offers.** Coin bundles, the coin boost, the premium pass and the three exclusives, with "coming soon" until the product ids exist.

On 28 December 2026 the owner's new lobby replaced the lobby and the Punch Park of stage 4: the three-punch tutorial, Punch-a-Pop, the hopping dummies and the island of the concept picture. On the same day the owner's update of the menus took the place of the six buttons and the seven shop tabs of stages 8 to 10. On 1 January 2027 the knockout replay came after a knock-off of stage 4.

## Open items and assumptions

These items are not decided yet. The agent builds a placeholder where needed and does not guess a final answer.

| Item | Who decides | Status |
|---|---|---|
| Which tiles fall and when | Owner | Starting schedule set on 17 Dec; tuned while playing |
| Lobby mini-game for waiting players | Owner | Punch-a-Pop, since 28 Dec (Punch Park before that); the agent decides its details |
| The weekly shop display | Owner | The hand-made lobby of 25 Dec had a stand with this week's three picks. The concept picture has none, so the new lobby has none either. The code is still there: tell the agent if you want it back, and where (28 Dec) |
| Closed playtest with friends | Owner | After stage 6 or at the end |
| The look of the knockout replay | Owner | Built and tuned by the agent on 1 Jan: the camera, the slow motion, the sounds and how the body swings in the air. The owner has not judged it yet |
| Cosmetics and glove skins | Owner | Owner makes the art and content; about 28 at launch, more added later |
| The shop's art and the logo | Owner | The design of 24 Dec counts on a second package with the art and lettering of the cosmetics, and on the approved logo. Neither has come yet, so the game draws every picture itself, and a palm island stands in the logo's place (25 Dec) |
| Bombastic GitHub link | Owner | Added in Technical rules |
| Final game name | Owner | Working title; check Roblox search first |
| Tutorial dummy details | Agent | Agent decides within the rules above |
| Server size on Roblox | Owner | Now 60, while a match takes 8, and the first 8 who joined always go first. The agent recommends a server size of 8; a fair queue for bigger servers would have to be built (23 Dec) |
| A fight that gets stuck | Owner | Should not happen any more: tiles that fail are taken away, and a fighter without a body is out. If it does, it is only written to the log. Ending such a match without a winner, and what it would then pay, is the owner's choice (23 Dec) |
| Weekly wins read from the saved data | Owner | Now every win is added to the board's own list, so after a crash or a lost answer from Roblox the board can be a win off. The agent recommends taking the number from the player's saved data, before launch, while there are no real wins to move over (24 Dec) |
| Who can hit the targets | Owner | Decided on 28 Dec: everyone in the field has a round of their own, and the first glove on a pop gets its points |
| Trading wins with a friend or a second account | Owner | Three possible rules, with the agent's advice, are in docs/codex/TECHNICAL-REVIEW.md, "Farming in small servers" (22 Dec) |
| A glove that already hit someone and then meets another glove | Owner | It clashes, because it is still on its way out (the agent's reading of the 22 Dec note, see Glove clash); the owner can choose to let it pass through instead |

### Assumptions

- Glove reach is 8 studs. The original Wii Party minigame has a longer reach, so this may need tuning.
- No bots in matches at launch. Bombastic's bots are a reference for later. Punch-a-Pop and the hopping dummies make sure a player alone in a server still has something to play.
- The starting numbers (33% per punch, the push curve, 0.2 s extra after a miss, the 1 s combo window, 0.5 s protection, and the glove clash's hop of 2.5 studs back and 1.5 up in 0.35 s) are guesses to tune while playing.
- The match length of 60 to 90 seconds depends on the tile schedule.
- Roblox's normal walking speed and jump are used. Bombastic's walk speed 20 and jump height 7.2 are only a reference.
- The game copies no Nintendo or Wii Party branding, art, names or audio.
- The progression numbers (15 coins and 5 XP for taking part, 5 per 10 seconds alive, 10 per knock-off, 350 XP per tier, shop prices, quest rewards, the coins in the lobby) are starting values to tune while playing.
- Tier 30 in about 10 hours of play is a target, and the real pace is checked after the first season.
- Boxes are never sold and never come from anything bought with Robux, so they are not paid random items. If boxes are ever sold or put in a paid reward, Roblox's rules on shown odds and restricted countries apply and the design must be revisited first.
