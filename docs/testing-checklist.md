# Testing checklist for the owner

22 Dec 2026. This is what needs you: tests with several real players, real phones, controllers, real lag, saving and
real Robux purchases. The agent can only play alone in Studio, with test fighters standing in for other players, so it
cannot run these. Tick each box, and note anything odd (with the device and roughly when) in
`docs/codex/PLAYTEST-LOG.md`, or tell the agent.

## What the agent already checked

These passed on 22 Dec 2026 (details in `docs/codex/PLAYTEST-LOG.md`):

- The code checks and 442 unit tests, which cover the rules: punches, damage, knockback, the match, falling tiles,
  coins and XP, the shop, the Battle Pass, quests, boxes, Robux payments, the weekly wins board and the referee.
- Studio playtests with one player and two test fighters: punching, knock-offs, winning, the shop, the Locker, the
  Battle Pass, the Robux tab ("coming soon"), and the referee (see "The referee" below).

What the agent cannot check: more than one real player, phones, controllers, lag over the internet, saving to Roblox,
real Robux purchases and the analytics dashboard.

## Before you start

- [ ] **Studio with several players.** In Studio's Test tab, choose Clients and Servers (Roblox calls it "Server &
      Clients" in some versions), pick 2 players and press Start. Studio opens one window per player. Test fighters
      join these matches too; that is expected.
- [ ] **A private test of the published game.** Publish (only you do that), keep the game private or friends-only,
      and invite one or two friends. Saving and Robux purchases only work in the published game.

## 1. Several players (2, then 4, then 8 if you can)

- [ ] The lobby countdown starts once 2 players are ready, and stops if one turns on AFK.
- [ ] Both players punch each other at the same moment: both get hit (a trade).
- [ ] The kill feed names the right player, and the payout pop-up counts the knock-off.
- [ ] Two players falling in at exactly the same moment shows "Draw!" (hard to time; try a few times).
- [ ] A player who joins during a match waits in the lobby; "Back to lobby" works after being knocked out.
- [ ] Everyone sees everyone's glove, spring, hit effect, splash, comic words and title.
- [ ] A player who leaves mid-match counts as out; the last one left wins.
- [ ] With a real friend: the friend bonus shows in the payout.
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
- [ ] The Shop, Locker, Battle Pass, Quests and Settings windows fit, scroll, and close.
- [ ] The game stays smooth in a full fight with splashes and effects, and the phone does not get very hot after
      10 minutes.
- [ ] If Roblox shows a video ad while the game loads, the player still gets their character and the tutorial after
      it ends.

## 4. Controllers (Xbox or PlayStation, on a PC or a console)

- [ ] X and the right trigger both punch, and the hint on screen says so.
- [ ] Every lobby button (Locker, Shop, Battle Pass, Quests, Settings, AFK) and every window button can be reached and
      pressed with the controller alone (Roblox's own menu selection).
- [ ] "Back to lobby" can be pressed with the controller after being knocked out.

## 5. Saving and Robux (published game)

- [ ] Rejoin: coins, XP, cosmetics (owned and worn), the Battle Pass, quests, settings and the finished tutorial are
      all kept.
- [ ] The weekly wins board shows wins from every server.
- [ ] Once you made the products (see `docs/robux-setup.md`): buy each one once. The coins or boost arrive, with a
      "Thank you" pop-up; buy two coin bundles quickly one after the other: both are paid once.
- [ ] The analytics dashboard (Creator Dashboard) shows matches, punches and the referee count ("PutRight").

## The referee (new on 22 Dec)

During a fight the server now watches where every fighter really is, because a player's own computer moves their
character. It puts back a fighter who moves while their glove is out, runs much faster than walking, jumps across the
platform, or hangs in the air (the server takes over, so they drop). It never removes anyone. In Studio each
correction shows in the Output window as "[Referee] Put … right (…)", and the published game counts them in the
analytics as "PutRight".

- [ ] Normal play (walking, jumping, punching, being knocked down, standing up, falling off) never shows a "Put …
      right" line, also with lag.
- [ ] If an honest player is ever put back, note what they were doing: the limits can be loosened in
      `Config.referee`.

## Before launch

- [ ] Set `Config.pass.firstSeason` to the launch Monday. Battle Pass progress made under the old dates (while
      testing the published game) starts again then.
- [ ] Add season 2's rewards and its premium product before season 1 ends (see `docs/robux-setup.md`).
- [ ] Make the Robux products and passes, paste their ids into `Config.robux`, and leave free trials off.
- [ ] Decide about reward farming in small servers (the agent's 22 Dec review lists the options).
