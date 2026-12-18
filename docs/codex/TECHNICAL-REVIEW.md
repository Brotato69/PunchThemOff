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
