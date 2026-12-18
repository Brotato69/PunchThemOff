# Decision register
The current on-disk docs/design.md dated 17 Dec explicitly says the outside review changes were approved. This register records that source, not a new approval for unrelated proposals.
| Decision | Status |
|---|---|
| 2–8, no live bots, identical glove/hull, last standing | Owner baseline |
| 33% damage, strong first throw, .2s whiff lock, fixed aim, 1s combo, .5s post-stand | Approved Dec 17 tunable starting values |
| Exact draw (no random winner), spectate or return, Punch Park | Approved revision |
| Section warning/collapse at 25–55s and onward | Approved starting schedule |
| 30 tiers/350 XP, no paid tier skips, no random pass rewards, boxes only earned through weekly quests, coin boost only | Approved revision |
| Owner reviews at end, agents test remaining stages without intermediate approvals | Existing CLAUDE.md workflow; ask before significant unapproved gameplay change |
| Existing stage 1–3 done, main logs stage 4 | Source-reported status, not independent engine verification |
| Exact balance tuning, duration, name/art, product prices/IDs, closed test timing | Open or tunable per current GDD |
| Earlier 20%/100-tier/whole ring proposals, randomized tie, extra cooldown alternative | Superseded or not approved; do not revert |
Add new entries with date, decision, owner sign-off where necessary, rationale and test evidence.

## Entries since the handoff

| Date | Decision | Sign-off | Why | Evidence |
|---|---|---|---|---|
| 18 Dec 2026 | The review documents are used with the Claude and Rojo workflow. CLAUDE.md stays the main instruction file and keeps tracking which stages are done (it is not frozen); AGENTS.md was adjusted to say so. The zip's own START-HERE.md and PACKAGE-MANIFEST.json describe the zip, not the repository, and were left out. | Owner asked for it; details by the agent | One place for the stage status, so every session knows where the build stands | This commit |
| 18 Dec 2026 | Balance experiments stay on main, one change at a time, each logged here with its evidence, instead of a branch per experiment | Agent | Every number lives in Config.luau and every change is its own small commit, so the history already keeps each baseline | — |
| 18 Dec 2026 | A run of early punch presses cannot punch faster than one punch per glove cycle (new Config.glove.runSlack = 0.5 s, on top of startSlack = 0.1 s) | Agent; no change for honest players | The 0.1 s lag allowance let a cheating client punch every 0.4 s instead of every 0.5 s: 25% more punches | Punches.spec (3 new tests); Studio, see PLAYTEST-LOG.md |
| 18 Dec 2026 | A fighter who resets within the 6 s credit window gives the knock-off to whoever hit them last. Leaving the game still gives no credit. | Agent; fills a gap in the design's credit rule | Without it, a player flying toward the water could reset to take the knock-off (coins and quest progress from stage 7) away from the hitter. Leaving costs the leaver their match, so it is no free trick. | Studio, see PLAYTEST-LOG.md |
| 18 Dec 2026 | Falling tiles: the centre pieces fall one every 4 s, the first 7.5 s after the last middle-ring section (85 s), so the last falls at 113 s. Each ring's pairs start from a random side (side 1 falls with side 2 or with side 8), in a random order. | Agent; the design left the centre's pace open | Keeps every fight finite without rushing the final duel; random pairs and order leave no safe spot to learn | TileSchedule.spec; Studio, see PLAYTEST-LOG.md |
| 18 Dec 2026 | A warned tile gets a white outline and flashes red and yellow while it shakes; a dropped tile sinks into the water over 1.2 s | Agent | A red flash alone hardly showed on the coral rim | Screenshot, see PLAYTEST-LOG.md |
