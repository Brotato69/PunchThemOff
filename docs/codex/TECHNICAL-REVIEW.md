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
