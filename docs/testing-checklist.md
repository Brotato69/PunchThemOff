# Testing checklist for the owner

1 Jan 2027. This is what needs you: tests with real people, real phones, controllers, real lag, saving and real Robux
purchases. The agent plays in Studio, alone with test fighters or with two or three simulated players, so it cannot run
these. Tick each box, and note anything odd (with the device and roughly when) in `docs/codex/PLAYTEST-LOG.md`, or tell
the agent.

## What the agent already checked

These passed between 22 Dec 2026 and 1 Jan 2027 (details in `docs/codex/PLAYTEST-LOG.md`):

- The code checks and 821 unit tests, which cover the rules: punches, glove clashes, damage, knockback, the match,
  falling tiles, coins and XP, the shop, the Battle Pass, quests, boxes, Robux payments, the weekly wins board, the
  referee and the knockout replay.
- Studio playtests with one player and two test fighters: punching, knock-offs, winning, the shop, the Locker, the
  Battle Pass, the Robux tab ("coming soon"), and the referee (see "The referee" below).
- Studio playtests of the glove clash with one player and four test fighters: all eight cases of the design note, the
  player's own clash (the hop, the shake and the Screen Shake switch, punching again after landing) and the analytics
  (see "Glove clashes" below).
- Studio playtests of hits on real bodies (23 Dec): fighters of 0.7, 1 and 1.85 times the standard size all hit each
  other, one hit per punch, and Punch Park works with a small and a very tall avatar (see "Hits on the real body").
- About 350 of the player's own punches in Studio (23 Dec), comparing the glove on the screen with what the server
  counted: running, turning, jumping and standing, without lag and with Studio's 4G and 3G simulation (see "Punches on
  the run"). On 31 Dec again, with hits that show at the touch: about 100 punches, without and with a delay (see "A hit at
  the touch").
- The menus and the shop (28 Dec). On seven screen sizes, with a mouse, by touch and with a controller's selection: every
  window and tab, buying, equipping, too few coins, double clicks, "coming soon", and a match that starts while a window
  is open. With two simulated players, also on a bad connection: who sees which menus, and buying at the same moment
  (see "The menus and the shop").
- The new lobby (28 Dec), with one, two and three simulated players, on a computer, on the smallest phone in Studio's
  device preview and with a bad connection: the tutorial, Punch-a-Pop, the hopping and golden dummies, the daily limit,
  whole matches, and leaving or resetting halfway (see "The new lobby").
- The knockout replay (31 Dec and 1 Jan): dozens of knock-offs from every side and at every damage, filmed and looked at
  frame by frame, on a computer, a tablet and two phones in Studio's device preview, with small, tall, wide and fully
  dressed players, with a bad connection, at 20 frames a second, and with two simulated players (see "The knockout
  replay").

What the agent cannot check: real people, more than three players at once, real phones and controllers, lag over the
internet, saving to Roblox, real Robux purchases and the analytics dashboard.

## Before you start

- [ ] **Studio with several players.** In Studio's Test tab, choose Clients and Servers (Roblox calls it "Server &
      Clients" in some versions), pick 2 players and press Start. Studio opens one window per player. Test fighters
      join these matches too; that is expected.
- [ ] **A private test of the published game.** Publish (only you do that), keep the game private or friends-only,
      and invite one or two friends. Saving and Robux purchases only work in the published game.

## 1. Several players (2, then 4, then 8 if you can)

- [ ] The lobby countdown starts once 2 players are ready, and stops if one turns on AFK.
- [ ] Both players punch each other face to face at the same moment: the gloves clash (no damage, both hop back).
      A little to the side, so the gloves slide past each other: both get hit (a trade).
- [ ] The kill feed names the right player, and the payout pop-up counts the knock-off.
- [ ] Two players falling in at exactly the same moment shows "Draw!" (hard to time; try a few times).
- [ ] A player who joins during a match waits in the lobby; "Back to lobby" works after being knocked out.
- [ ] Everyone sees everyone's glove, spring, hit effect, splash, comic words and title.
- [ ] A player who leaves mid-match counts as out; the last one left wins.
- [ ] With a real friend: the friend bonus shows in the payout.
- [ ] One of you is punched into the water while the others fight on: only that player sees the replay, and nobody else
      notices anything of it.
- [ ] With 8 players: how long matches last (the target is 60 to 90 seconds), and whether the game stays smooth.

## 2. Lag

- [ ] In Studio: File → Studio Settings → Network → Incoming Replication Lag, set to 0.2 (200 ms), then play with
      2 players in Clients and Servers. Punches that look like hits should count; nothing should feel unfair. Set it
      back to 0 afterwards.
- [ ] In the published game, play with a friend far away or on mobile data.
- [ ] During both: honest players must never be "put back" by the referee (see below).

## 3. Phones (real ones, not only Studio's device preview)

- [ ] The PUNCH button is big and on the right; the jump button is next to it.
- [ ] Walking with the thumbstick and punching at the same time works; turning while the glove is out does not sweep
      it sideways.
- [ ] The damage numbers, the alive counter and the kill feed are readable on a small phone held sideways.
- [ ] The Shop, Locker, Rewards, Battle Pass, Quests and Settings windows fit, scroll, and close.
- [ ] While a window is open in the lobby, the thumbstick and the jump and PUNCH buttons are gone; after closing they are
      back and work. They are also gone while you watch after a knock-out.
- [ ] After a match, the payout card stands at the bottom between the menu buttons and PUNCH, and you can read it.
- [ ] In Punch-a-Pop, the score at the top left is easy enough to see while you punch.
- [ ] The knockout replay runs smoothly, and Skip and Watch match are easy to press with your thumb.
- [ ] The game stays smooth in a full fight with splashes and effects, and the phone does not get very hot after
      10 minutes. It is still as smooth after ten matches as after the first one.
- [ ] On an old or cheap phone: opponents on the far side of the platform never vanish.
- [ ] If Roblox shows a video ad while the game loads, the player still gets their character and the tutorial after
      it ends.

## 4. Controllers (Xbox or PlayStation, on a PC or a console)

- [ ] X and the right trigger both punch, and the hint on screen says so.
- [ ] Every lobby button (Shop, Locker, Rewards, the gear, Sit out) and every window button can be reached and pressed
      with the controller alone (Roblox's own menu selection).
- [ ] "Back to lobby" can be pressed with the controller after being knocked out.
- [ ] In the knockout replay Skip is selected by itself, and one step to the right is Watch match.
- [ ] The selection goes into every window that opens, stays inside it, and is back on its button after closing. When a
      match starts, A jumps at once, whatever was selected in the lobby.

## 5. Saving and Robux (published game)

- [ ] Rejoin: coins, XP, cosmetics (owned and worn), the Battle Pass, quests, settings and the finished tutorial are
      all kept.
- [ ] The weekly wins board shows wins from every server.
- [ ] Once you made the products (see `docs/robux-setup.md`): buy each one once. The coins or boost arrive, with a
      "Thank you" pop-up; buy two coin bundles quickly one after the other: both are paid once.
- [ ] The analytics dashboard (Creator Dashboard) shows matches, punches and the referee count ("PutRight"), how visits
      go ("TimeToFirstFight") and what players look at in the shop ("ShopOpened"). What to compare, and when, is under
      "Measurement plan" in `docs/codex/UI-SHOP-UPDATE.md`.

## The referee (new on 22 Dec, corrected on 23 Dec)

During a fight the server now watches where every fighter really is, because a player's own computer moves their
character. It puts back a fighter who moves while their glove is out, runs much faster than walking, jumps across the
platform, or hangs in the air (the server takes over, so they drop). It never removes anyone. In Studio each
correction shows in the Output window as "[Referee] Put … right (…)", and the published game counts them in the
analytics as "PutRight".

The first version (22 Dec) had a bug: it also put honest players back a few studs when they punched while running,
almost every time. That is fixed: 80 punches in a row while running, turning and jumping, with and without lag, were
all left alone, and the cheats are still caught.

- [ ] Normal play (walking, jumping, punching, being knocked down, standing up, falling off) never shows a "Put …
      right" line, also with lag.
- [ ] If an honest player is ever put back, note what they were doing: the limits can be loosened in
      `Config.referee`.

## Hits on the real body (new on 23 Dec)

A punch now hits a player's real head, torso, arms and legs, instead of one standard body for everyone (your decision
in the 23 Dec review file). The glove and its reach are the same for everyone. Two things to know: a head-on punch has
to come about 0.8 studs closer than before (a real chest is thinner than the old standard body), and a very tall avatar
holds its glove a bit lower than its chest, so it cannot punch over small players.

- [ ] Play with your own avatar, a very small one and a very large one (friends with unusual avatars are perfect):
      punches land where they look like landing. A hit that visibly misses, or a miss that visibly touches, is worth
      noting with the avatar's name.
- [ ] The reach feels right. If punches seem to fall short, raise `Config.glove.bodyContactTolerance` (now 0.15 studs)
      a little; if they hit without touching, lower it.
- [ ] Hats, hair, wings and big accessories never take a hit.
- [ ] The glove looks good in front of each avatar, also while walking and jumping.

## Punches on the run (new on 23 Dec)

The server sees a moving player a moment late. Because of that, most punches thrown while running, or right after a
turn, did not count although they touched on the player's own screen, and some punches in a jump hit without touching.
The server now works out where the player really stood and faced. In the agent's test every punch that clearly touched
counted (72 of 72, and 53 of 53 on a 4G line), and none that clearly missed did.

- [ ] With a friend: run at each other, turn, jump and punch. What touches on your own screen counts, and what misses
      does not.
- [ ] A known limit, only worth a note if it spoils a fight: on a very bad line (ping 400 ms) a punch in a running jump
      can still be judged wrong.
- [ ] Going over the edge is out: nobody can hang on the side of a tile or climb back up any more. Only a player who
      is barely over the edge can still step back.

## A hit at the touch (new on 31 Dec)

What you asked for on 29 Dec: the hit shows the moment your glove touches somebody, not when the spring is all the way
out. The glove then stops against the body and pushes it away. The server still decides whether it counts, so the damage
and the throw follow a tenth of a second later.

- [ ] Stand right in front of a dummy and punch: bang at once, and the dummy flies off. The same right after you turn
      around, and while you run at it.
- [ ] With a friend: the punch feels as if it lands when you see it land, for both of you.
- [ ] If the glove should press deeper into the body or less deep, tune `Config.effects.pressStuds` (now 0.5 studs).
- [ ] A known limit: somebody who runs past is drawn a bit behind where they really are, so your glove can go through
      their picture without a hit, as in every online game. A hit that is shown but does not count should not happen;
      note it if it does.

## The knockout replay (new on 1 Jan)

Whoever is punched into the water sees it again right after, in slow motion: the punch from the side, the fall, and the
splash. Then they stand in the lobby. Only they see it, and the fight goes on for everyone else. Your eye counts most
here.

To see it as often as you like in Studio, press Play and wait for "GO!". Click the Client/Server button at the top so that
it says Server, press Ctrl+9 for the Command Bar, paste this line and press Enter. Then click the button again at once to
go back to Client, and stand still: four seconds later a test fighter steps up and punches you off.

```lua
game.ServerStorage.DevHooks.KnockOff:Invoke(game.Players:GetPlayers()[1])
```

It also works with 2 players in Clients and Servers: punch one window's player off with the other.

- [ ] The film makes you laugh or wince, and not just wait. Tell the agent what should be slower, faster, closer or bigger.
- [ ] In the air your body leans back and your arms and legs swing. In the fight itself a body flies off stiff. Do you like
      that? If not, it is one number (`leanDegrees` and `trail` in `Config.knockoutReplay`, both 0).
- [ ] The sounds: a low, slow punch, whoosh and splash, with the fight softly behind them. The agent cannot hear them.
- [ ] Skip, and Watch match while others are still fighting. Without a press you are in the lobby when it is over.
- [ ] Walk off the platform, and reset your character: no film.
- [ ] After ten knock-offs in a row: is it still fun, or too much? `enabled = false` switches it off, and
      `maxPresentation` makes it shorter.
- [ ] Settings: with Screen Shake off the picture stays calm, with Sound Effects off it is silent. (Roblox's own sound of
      a body that dies is still heard then, as it was before. Tell the agent if that has to go too.)

## A match always ends safely (new on 23 Dec)

The agent put faults into the game on purpose in Studio: saved data that comes 25 seconds late, characters that fail
to load, tiles that cannot drop, a broken body, an error halfway through paying, and a fight that hangs. Every match
ended, everyone came back to the lobby with one character, and the next match was normal. You cannot test this by
hand, but if anything like it ever happens, the Output window (in the published game: the developer console, F9)
shows a line with "A step failed, and the game carried on" or "The fight is stuck". Please send that line to the
agent.

- [ ] In the published game: after joining, the countdown waits until your saved data is there (usually a second or
      two), and a player is never left without a character.

## Glove clashes (new on 22 Dec)

When two gloves on their way out meet, both punches end in a clash: a metal clank with the boing, a white spark, and
both players hop back with their arms up, unhurt (see "Glove clash" in `docs/design.md`). The agent tested every case
of the design note with test fighters; these need real players and your judgement.

- [ ] Face to face, both press at the same moment: the clank, the spark, both hop back with their arms up, no damage,
      and both can punch again right after landing.
- [ ] The hop feels right (about 2.5 studs back and 1.5 up in 0.35 s). If not, tune `Config.glove.clashHopDistance`,
      `clashHopHeight` and `clashHopSeconds`.
- [ ] The arms-up pose reads as a startled "whoa!" (`Config.effects.clashArmsUpDegrees` and `clashArmsOutDegrees`),
      and the clank sound fits (swap it in `src/shared/Game/SoundSpots.luau`).
- [ ] Everyone sees the other players' clashes: the spark, the hop and the arms going up.
- [ ] With lag (0.2 s, see "Lag"): gloves that visibly meet clash, and a player who was clearly first still hits.
- [ ] A clash near the edge can hop a player into the water; the other player then gets the knock-off in the feed and
      the payout.
- [ ] On a phone and with a controller: the shake on a clash is small, and the Screen Shake switch turns it off.
- [ ] Decide: a glove that hits someone standing between two players still clashes with the other glove if they meet
      after that (the open item in `docs/design.md`). Tell the agent if it should pass through instead.

## The new lobby (new on 28 Dec)

The island after your concept picture, 64 by 44 studs. Walk around on it first; your eye counts most here.

To be a new player again in Studio, press Play, open the Command Bar on the Server (see "The menus and the shop" for how)
and run:

```lua
game.ServerStorage.DevHooks.NewPlayer:Invoke(game.Players:GetPlayers()[1])
```

This one makes the next golden dummy come at once:

```lua
game.ServerStorage.DevHooks.GoldenDummy:Invoke()
```

- [ ] Compare the island with your picture. Tell the agent what should be different.
- [ ] The first minute as a new player: you see at once what to do, and the third punch feels great.
- [ ] Punch-a-Pop with a friend: fighting over the same pops is fun, and it is clear who got which pop. The number of
      pops, 2.2 seconds and 1 golden one in 8 are first guesses (`Config.lobbyActivities`).
- [ ] The golden dummy: exciting, not annoying, and it comes often enough (now every 2 to 3.5 minutes).
- [ ] On your phone: you can see the pops and the dummies behind your character, and it stays smooth.
- [ ] With 4 to 8 players: enough room on the right half, and nobody stands in the way of new players.
- [ ] The water around the arena is brighter now too, as in the picture. Tell the agent if you want the old water back.
- [ ] Decide whether the stand with this week's three picks of the shop comes back, and where.

## The menus and the shop (new on 28 Dec)

The lobby has three buttons now: Shop, Locker and Rewards (the Battle Pass and the Quests are behind it), and a small
gear for the settings. The shop has three tabs: Featured, Cosmetics and Robux. Its look is still your Glove Bay design of
24 Dec. Your opinion counts most here.

To give yourself 5,000 coins in Studio: press Play, click the Client/Server button at the top so that it says Server (the
picture gets a green border), press Ctrl+9 for the Command Bar, paste this line and press Enter. Then click the button
again to go back to Client. It only works in Studio.

```lua
game.ServerStorage.DevHooks.Coins:Invoke(game.Players:GetPlayers()[1], 5000)
```

- [ ] As a new player (see "The new lobby"): no menu is in the way, and the three buttons come up after the third punch.
- [ ] Look for the Battle Pass and the Quests as if you did not know: do you find them behind Rewards?
- [ ] Shop, then Cosmetics: scroll through everything on one page, and try the filter. Press a card: the item moves in
      its own window, and only there you buy it or put it on.
- [ ] Double click on "Buy" of something of 1,500 coins or more: it must ask first and take nothing.
- [ ] Compare the shop with your four pictures, on a computer and on a phone. Tell the agent what should be different.
- [ ] Send the two things that were not in the ZIP: the approved Punch Them Off logo (a palm island stands in its place
      now), and the package with the art and lettering of the cosmetics (the game draws every picture itself now).
- [ ] The glove now looks like a boxing glove in the fight too, with a round spring, and Golden Knuckle is polished gold.
      Its reach and hits are the same. Tell the agent if you want the old look back.
- [ ] On a phone: the cards and the Buy buttons are easy to press with your thumb, and nothing lies under the camera hole
      or the rounded corners of the screen.
- [ ] Buy something on mobile data: the button shows dots until the server answers, and it is paid once.

## Before launch

In Studio, the Output window lists what is left at the start of every playtest, as "[Launch] Before going live".

- [ ] Set the server size (the most players in one server) to 8, in the place's settings on the Creator Hub or in
      Studio. It is 60 now, but a match takes 8 players, and in a fuller server whoever joined last never gets a
      turn. If you want bigger servers, tell the agent: then a fair queue has to be built first.
- [ ] Set `Config.pass.firstSeason` to the launch Monday. Battle Pass progress made under the old dates (while
      testing the published game) starts again then.
- [ ] Add season 2's rewards and its premium product before season 1 ends (see `docs/robux-setup.md`).
- [ ] Let Roblox delete a player's data by itself when that player asks for it. On the Creator Dashboard, open the
      game, then Configurations > Data stores manager > RTBF Deletion > Create Template, twice: a Standard Key for
      data store `PlayerData_v1`, and an Ordered Key for data store `WeeklyWins_v1`. The key pattern of both is
      `{UserId}` and the scope is `global`.
- [ ] Make the Robux products and passes, paste their ids into `Config.robux`, and leave free trials off.
- [ ] Decide about reward farming in small servers (the agent's 22 Dec review lists the options).
