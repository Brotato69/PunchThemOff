# Continue existing ten-stage development
0. Audit only: inspect actual current source and stage status; run feasible baseline checks/pair tests; report what is confirmed, missing, or uncertain. Use actual current owner design.
1–3. Existing arena/glove/knockback reported done; verify existing behaviors and review changes, do not rebuild. Correct only confirmed discrepancies and defects.
4. Finish/verify lobby & match flow: current stage 4 systems, exact draw/credit, spectate/return, tutorial, Punch Park moving targets, 20-second round, score/best and board, no cross-player lobby hits. Integrate payout caps at 7.
5. Implement/verify paired warning collapse schedule using modular arena, timing/randomization, full reset; test human 2–8 and forced end/draw.
6. HUD/audio/FX: overhead damage, simple alive/kill feed and feedback, original tropical comic style; real mobile/controller/ping and PC. Owner chooses closed friends playtest after 6 or at end, no claiming human test automatically. Core game ready without progression.
7. Data/payout: existing ProfileStore layer, match rewards, coin/XP pop-up, capped practice payout, analytics, idempotent claims. Test reconnect/leave/AFK/save failure.
8. Cosmetic locker/shop, equal stats, six slots, 28 target content, verify entitlement and visibility; owner art.
9. Approved 30-tier pass, known rewards, quests, earned weekly boxes/no paid dependency, seasons and premium retroactive claims, titles. Verify current rules before enabling.
10. Robux: approved coin boost, coin bundles, premium and exclusives; product IDs placeholder until owner supplies. Validate receipts, retries, no duplicate rewards or gameplay advantage. Test prod and owner publishes.
After approval to proceed follow CLAUDE.md autonomous workflow: implement/test each stage and record evidence, no automatic owner checkpoint per stage unless asked. Ask for major deviations and real blockers. Verify changes with scripts/check.sh and test.sh if available, keep code baseline and reversible experiments.
