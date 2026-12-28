# Current source snapshot — static review
> Note, 18 Dec 2026: this reviews the 17 Dec snapshot. Punch Park was built later that day, after the snapshot was taken, and PLAYTEST-LOG.md has what has been checked since.
December 17 source contains 81 src Luau files, including 20 colocated specs, and about 8,731 src/test lines. CLAUDE.md reports stages 1–3 done; main.server.luau logs stage 4. No live engine verification by this handoff. The stage-4 code includes lobby, match flow, spectating, BackToLobby, training dummy, player data/profile loading and HUD. These are not proof that stage 4 or rewards are finished. Punch Park, scheduled collapse and later progression need current code verification; no dedicated implementation found in this static review.

| Area | Inspect existing path relative to src | Recommended check |
|---|---|---|
| Punch authority | server/Match/PunchService.luau, Punches.luau, PositionHistory.luau; shared/Game/PunchRules.luau | Already locks direction and uses standardized geometry + position history; check dedup, early/start slack, remote spam, phase gating, lag/trades and hit-vs-miss result. |
| Knockback | server/Match/Knockdowns.luau, shared/Game/KnockRules.luau, shared/Character/Ragdoll.luau | Already one-second combo window and standing protection. Verify no repeated reset of down.since and timing of recovery/cancel; trace all hits. |
| Arena | server/Arena/Arena.luau, shared/Game/ArenaLayout.luau | Reuse existing modular tiles; confirm removal/reset schedule and map preview. |
| Match/roles | server/Match/MatchFlow.luau, MatchService.luau, Elimination.luau, HitLog.luau, BackToLobby.luau; shared/Game/MatchMachine.luau | Test exact draw, simultaneous elimination, credit expiry, AFK/late join/disconnect and spectate vs return to lobby. |
| Lobby/practice | server/Lobby, Dummies/TrainingDummy.luau | Verify tutorial persistence and remaining Punch Park gap; not live bots. |
| Persistence | server/Data/PlayerData.luau, ProfileLoader.luau, shared/Game/PlayerProfile.luau | Preserve existing profiles. Verify safe load/save, idempotency, payout schema migration before stage 7. |
| Developer controls | server/DevHooks.luau, main.server.luau, prod.project.json | Ensure Tune/test fighters cannot be used in a live server; confirm no test or dev packages in prod. |
| Client | client/Punch, UI/Hud.luau, Spectate/Spectator.luau | Immediate glove feedback consistent with server result; phone/console, camera, readable FX. |

Commands are already present: bash scripts/setup.sh, bash scripts/check.sh (Stylua/Selene/Rojo build & LSP), bash scripts/test.sh (Studio), bash scripts/preview.sh (edit-mode arena preview), rojo serve. CI/checks not run by this package author; distinguish actual pass from not run. Existing Bombastic link is in CLAUDE.md. Use as reference only; no bomb-specific copy.

## Post-development review, 22 Dec 2026

After all ten stages, an outside review (ChatGPT, on the GitHub ZIP) named six areas to check. The agent checked each
against the code and Roblox's current documentation. Decisions are in DECISIONS.md and checks in PLAYTEST-LOG.md; the
owner's own tests are in `docs/testing-checklist.md`.

| Area | Confirmed? | What was found | What changed |
|---|---|---|---|
| 1. Punch lock, speed, flying and teleports | Yes | The 3-2-1 lock and knockdowns were enforced (the server takes over the character), but the lock while the glove is out was only on the player's own screen, and nothing on the server checked speed, teleports or hanging in the air. A cheater could punch and walk away, or hover over the water, where falling in is the only way out. | A server referee (Referee, RefereeService): moving while punching, teleporting and running too fast put the player back; hanging in the air makes the server take over, so they drop. Limits allow for lag; nobody is removed. Tested in Studio with pretend cheats. Roblox's Server Authority is the complete fix but needs the owner (see DECISIONS.md). |
| 2. Robux receipts: the 50 remembered purchases | No | Roblox only offers an unanswered purchase again when the player buys something else or rejoins, so at most one or two newer purchases come between; an answered one never comes back. | Nothing. |
| 2. Robux receipts: the save wait | Partly | The wait lasts until the player leaves, which is right (Roblox accepts a late answer and has no timeout), but while saving failed it asked for a new save every 5 seconds per waiting purchase, faster than Roblox allows writes to one player's data (every 6 seconds), so requests piled up. | SaveWait: a save at once, then after 10, 20, 40 and every 60 seconds; never twice within 7 seconds for one player. |
| 3. Weekly leaderboard saves | Yes | A win whose save failed was lost for good, and a winner who left at once was not counted. | WinsSaver keeps unsaved wins and tries every minute and when the server closes, adding up wins kept; given up only when their week is over. |
| 4. Reward and win farming in small servers | Yes, as an economy risk | See below. | Nothing yet: changing rewards needs the owner. |
| 5. Data, season rollover, release settings | Partly | Saving, session locks and the live build were sound. Two problems: the loops that start a new day, week or season and run the coin boost down stopped for good after one error (and one player's broken data stopped the others); and the pass knew its season only by number, so moving `firstSeason` before launch could carry testers' progress into the real season 1. | The loops carry on after errors, player by player (Safely.each); the pass remembers its season's start date too. |
| 6. Testing checklist for the owner | — | — | `docs/testing-checklist.md` |

### Farming in small servers (area 4)

Two players (friends, or one person with a second account) can trade wins: one walks off the platform at "GO!" and the
other wins. A round then takes about 23 seconds (15 s countdown, 3-2-1, a few seconds, 3 s winner), about 150 an hour.
The winner gets 5 (taking part) + 40 (1st) coins and XP, the loser 5 + 20 (2nd). Taking turns, each earns about 35
coins and 35 XP a match: about 5,000 of each an hour, plus the win quests (75 coins a day, 500 a week), and about 75
weekly wins an hour on the public board. For comparison, honest 2-player fights pay about 2,900 an hour, and 8-player
matches about 1,900; the design aims at tier 30 (10,500 XP) in about 10 hours. Options for the owner:

- A. The last place in a match gets no placement bonus (in a 2-player match the loser gets 0 instead of 20; in a
  3-player match 3rd gets 0). Matches of 4 or more players are unchanged.
- B. A win counts for the win quests and the weekly board only if the winner knocked someone off, or the fight lasted
  at least 30 seconds.
- C. The weekly board counts only matches with at least 3 fighters.

The agent recommends A and B together: they cost honest players almost nothing. A cuts what trading wins pays by
about a third (25 instead of 35 a match), and B stops it from filling the win quests and the weekly board.

Note, 28 Dec 2026: the new countdown (10 s instead of 15) and the new reward for taking part (15 coins instead of 5,
still 5 XP) make trading wins pay more. A round now takes about 18 seconds, about 200 an hour, and taking turns each
player earns about 45 coins and 35 XP a match: about 9,000 coins and 7,000 XP an hour, so tier 30 in about an hour and
a half. With A it would be about 35 coins and 25 XP a match. The advice stays the same, and matters more now.

## Second outside review, 23 Dec 2026

An outside review (ChatGPT, on the game's ZIP of that day) named ten points, PTO-01 to PTO-10, with proposed code. The
agent checked each one against the game, made it happen in Studio where it could, and fixed what was wrong. The test
against the avatar's body parts comes from the proposed code; most of the rest was written anew. The review also passes
on the owner's decision of 23 Dec that players are hit on their own avatar's body.

FIXED means it was wrong and is right now; NOT REPRODUCED means it was never seen to happen; PROPOSAL means the owner
decides. All tests are in PLAYTEST-LOG.md (23 and 25 Dec) and all decisions in DECISIONS.md.

| Point | What was found | Status | Changed in | Tests and results | What is left |
|---|---|---|---|---|---|
| PTO-01. The glove on the screen and the glove that hits | The server punched from, and hit, one standard body for everyone; the screen drew the glove from the avatar's own middle. So a hit could look like a miss, and the other way round. | FIXED | 646c1cb: AdaptiveHitboxes, AvatarGeometry, PositionHistory, Punches, GloveView | Hit from 11.6 studs and miss from 11.7, as calculated. Avatars of 0.7, 1 and 1.85 times the standard size hit each other. One hit per punch. | Very wide, tiny or bulky avatars (owner). The 0.15 studs of tolerance (Config.glove.bodyContactTolerance) are to be tuned by eye. |
| PTO-02. Which punch an answer is about, and the aim | Punches had no number: a late answer could end the wrong punch, and a refused punch kept its player locked. And the server judged runners from where they were 0.17 to 0.3 s before: only 17 of 73 clear hits counted. | FIXED | 7f4e56a, 1ac3efc, f545a20: OwnPunch, PunchClient, Net, PunchAim, Airtime, Punches | 72 of 72 clear hits counted and 0 of 72 clear misses. 4G: 53 of 53 and 0 of 48. 3G: 29 of 29 and 2 of 29. | With 400 ms of delay a punch in a running jump can still be judged wrong. After a quick turn the hit shows about 0.2 s after the touch, on 4G up to 0.33 s. |
| PTO-03. Cheating by moving during a punch | Somebody could leap next to a player and punch before the referee's next look. And the agent's own referee of 22 Dec was wrong: it put honest players back in 26 of 30 running punches. | FIXED | 2caf393, 7f4e56a: Referee, RefereeService, PunchService | None of 160 running punches put back. 6 of 6 leaps put back, with 0 hits. Walking on during a punch: 4 of 4 put back. | A hop of less than 20 studs outside a punch is allowed, because a bad connection looks the same. Roblox's Server Authority would close that (later, owner). |
| PTO-04. Saved data and payouts | A match could start before a player's saved data had come. One error while paying left everyone after that player unpaid. | FIXED | fbf1baf, 1039254: Eligibility, PlayerData, PayoutService, Draft | Data held back for 25 s: no match before it came. An error halfway: nothing counted by half, and the next match paid normally. Saved in the same moment as the payout. | Saving and rejoining in the published game (owner). A payout that fails is written to the log and not tried again. |
| PTO-05. Robux purchases that come twice | The latest 50 purchases were remembered. No purchase was ever seen to be paid twice. | NOT REPRODUCED; made safer anyway | fbf1baf, 1039254: the latest 500 are remembered; PlayerProfile, Receipts | Specs. Studio's test purchases paid once each. | Real purchases, once the products exist. All ids are still 0. |
| PTO-06. A character that fails to load | After one failure nothing asked again, so the player had no character for the rest of the visit. | FIXED | fbf1baf: Spawner, Safely | Four failing loads in a row: the fifth worked, one character, no match in the meantime. | Leaving during the tries is covered by a unit test only. |
| PTO-07. The feet of R6 avatars | Taken to be 2 studs too high, because Roblox gives no hip height for them. | FIXED | 646c1cb: AvatarGeometry.hipHeight | Specs. | NOT RUN in play: this place gives everyone R15 avatars. |
| PTO-08. A match that never ends | A tile that failed kept the rest of its part up, and a fighter without a body could never touch the water. | FIXED. Ending a stuck match without a winner is a PROPOSAL | fbf1baf, 1039254: TileFall, MissingBodies, MatchFlow, Elimination | One tile made to fail, then every tile, and a body taken away: the match ended normally each time. A fight that hangs is written to the log. 120 matches in a row, each paid once and nothing left behind. | What a stuck match should do, and pay (owner). |
| PTO-09. Hits before clashes | A body that may not be hit (knocked out, or a target that is down) used up the glove's contact, so the glove did not clash with another one behind it. | FIXED | 646c1cb: Punches, PunchService, PunchPark | Specs. In Studio two clashes and a trade, as the design wants. | Real players. |
| PTO-10. Ready for launch? | The live build had no test tools in it. The server size, the first season's date and the product ids are open. Found on the way: old bodies and labels stayed in the memory of the player's device, and on a phone short of memory an opponent could vanish. | FIXED, except for the owner's own points | fbf1baf: LaunchChecks, Bodies, DamageLabels, GloveView, the project files | After 20 new characters 20 old bodies were still held; now 1. The Output lists the open points at every playtest. | Server size, launch Monday and product ids; real phones, controllers and connections (owner). |

Found while testing these: Roblox takes the side of a platform tile for a ladder, so a fighter who went over the edge
could climb back up or hang there. Fixed in 6d0ce85 (Climbing).

Passing tests do not make the game ready for launch. What real players, phones, controllers and connections must show is
in `docs/testing-checklist.md`.

## Third outside review, 24 Dec 2026

The same reviewer looked at the version of 23 Dec (6d0ce85) and added new code, which the review itself says was never
run. Part of it had been built in the meantime. The agent checked every other point against the game, and Roblox's
documentation where that decides it.

| Point | Verdict | Why |
|---|---|---|
| Saved data first, paying on a copy and player by player, asking again for a character, tiles that fail, fighters without a body, the launch list | Already built (fbf1baf) | The same points as PTO-04, 06, 08 and 10. |
| Damage only once the body went down; no payment for a purchase without a valid number; a tile that fails goes at once | Taken over (1039254) | Never seen to happen, but right, and it costs nothing. |
| Trying a payout again, match numbers in the saved data, and a separate journal of rewards | Not taken over; everybody is saved right after every match instead (1039254) | Trying again would meet the same error. The journal would cost two more saves per player per match and rules for rewards that arrive days late. A server that crashes now costs its players at most the match they are in. |
| Never forgetting a purchase | Middle way: the latest 500 (fbf1baf) | A list that may never forget must one day refuse a purchase that is already paid for. |
| The referee checks every running punch at every step | Not taken over | Leaps are called off already (6 of 6, 0 hits), and a glove never goes out from further than 5.5 studs from where the player was seen. The new check's speed limit could take honest punches when a connection has a hiccup. |
| Server time and aim for other players' gloves | Not taken over | The glove would arrive on the screen before the message about the hit, so the hit would seem late. |
| A performance meter that stays in the game | Not needed | Measured once: with eight fighters punching, the server's punch step takes 0.50 ms on average and 3.8 ms at the longest, of the 16.7 ms there are. |
| Ending a stuck match without a winner | Owner decides | Recommended as a safety net. The owner must say what it pays. |
| Weekly wins read from the saved data | Owner decides | Recommended before launch, while there are no real wins to move over. Now a win can be missing on the board after a crash, or be counted twice when Roblox saves it but its answer gets lost. |
| A fair queue when a server has more than 8 players | Owner decides | Recommended instead: a server size of 8, which makes it unnecessary. |
| Only the player in a Punch Park round can hit its targets | Owner decides | A matter of taste: now everybody can, so friends can play together, but also spoil a round. The review adds that Punch Park is still simple; a redesign would be a phase of its own. |
