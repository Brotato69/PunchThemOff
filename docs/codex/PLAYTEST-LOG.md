# Playtest evidence
Record date/build, experiment, player count, device/ping, expected/observed, denominator, PASS/FAIL/NOT RUN and next action. Never invent a result: a check that did not run is NOT RUN.

## At the handoff (17 Dec snapshot)
This package has passed ZIP integrity and byte-for-byte source preservation checks only. No Roblox Studio or static toolchain tests were run here.

| Check | Result | Next |
|---|---|---|
| Current repo stage 4 verification | NOT RUN | Audit and baseline in T3 Code |
| Combat and simultaneous hit tests | NOT RUN | 2-client, 8-player, high ping and phone |
| Tile schedule and Punch Park | NOT RUN | Verify implementation against approved spec |
| Persistence/monetization | NOT RUN | Later stages, verify current rules |

## Results
In Roblox Studio on PC, with one real player, two test fighters (bodies run by the server) and the training dummy, without simulated lag, unless a row says otherwise. Distances are flat studs from where the body stood to where it stood up again.

| Date | Check | Setup | Expected | Observed | Result |
|---|---|---|---|---|---|
| 18 Dec | Static checks | bash scripts/check.sh | All pass | All pass | PASS |
| 18 Dec | Unit tests | bash scripts/test.sh | All pass | 181 of 181 | PASS |
| 18 Dec | Punch rate limit | A test fighter asks to punch every frame for 10 s; every punch misses (0.7 s lock each) | No faster than one punch per 0.7 s after a short head start | 15 punches: gaps of 0.60–0.65 s for the first five, then 0.70 s. The old rule allowed 17. | PASS |
| 18 Dec | Credit after a reset | Test fighter 1 punches test fighter 2, who resets 1.5 s later | Fighter 1 gets the knock-off | Log: "Test Fighter 1 knocked Test Fighter 2 off" | PASS |
| 18 Dec | Same hit reach for every avatar size | Victim (R15) scaled 0.8×, 1× and 1.3×, standing still, punched from 11.5 to 13 studs; 15 punches | The same result for every size | Hit from 11.5, 12 and 12.3 studs, miss from 12.8 and 13, for every size. Every body's hit point was at the same height (y = 23.00). | PASS. Two more punches ran during the 3-2-1, where hits are rightly refused (a mistake in the test script); repeated after "GO!". |
| 18 Dec | Throw, 1st hit (0% to 33%) | From the centre, standing still, 2 throws per size | About 10 studs | 0.8×: 8.8 and 8.4. 1×: 9.5 and 8.7. 1.3×: 10.7 and 10.5. | PASS. Large avatars slide 1.5–2 studs further, inside the normal spread from tumbling. |
| 18 Dec | Throw, 2nd hit (33% to 66%) | From the centre, 1 throw per size | Still on the platform (its edge is 32.5 studs from the centre) | 17.6, 16.9 and 18.2 studs | PASS |
| 18 Dec | Time to the next action | The same throws | Up quickly, then 0.5 s protection | Standing 1.14–1.27 s after a 1st hit and 1.45–1.80 s after a 2nd; hittable 0.5 s after standing | PASS |
| 18 Dec | First hit near the edge | 8.5 studs from the edge, 0% to 33% | Dangerous at any damage | Thrown off | PASS |
| 18 Dec | Unit tests after stage 5 | bash scripts/test.sh | All pass | 190 of 190 (9 new for the tile schedule) | PASS |
| 18 Dec | Falling tiles: whole schedule | One fight kept going on the centre pieces; every warning and drop timed on the server | Warnings 3 s before each drop; outer ring in 4 pairs 7.5 s apart from 25 s, middle ring the same from 55 s, centre pieces one every 4 s from 85 s | Exactly that: every warning 3.00 s before its drop, the outer pairs 7.5 s apart, the middle ring 30 s after the first outer pair, centre pieces 4.00 s apart. First warning 22.02 s after "GO!" (planned 22.00). | PASS |
| 18 Dec | A dropped tile holds nobody up | Fighters standing on tiles that drop | They fall in and are out | Every dropped tile stopped being solid at once; fighters on it fell and were out. A fight with fighters standing still on their start spots ended at 32.5 s; one on the centre pieces ended when they ran out (out at 85 s and 93 s). | PASS |
| 18 Dec | Warning and fall look | On the player's screen | A clear flash and shake, then the tile sinks | Shakes up to 0.14 studs; after the colour fix, a white outline and a red–yellow flash stand out on the coral rim (screenshot). The dropped tile sank 3.5 studs and faded a quarter in 0.6 s, and was removed after the screens had sunk it. | PASS (first version FAIL: the red flash hardly showed on the coral rim; fixed the same day) |
| 18 Dec | Platform back for the next match | After a fight | All 24 tiles, none warned or sinking | 24 tiles, 0 warned, 0 dropped | PASS |
| — | Warning sound for falling tiles | — | — | — | NOT RUN: sounds come with stage 6 |
| — | Match length with real players (target 60–90 s) | — | — | — | NOT RUN: needs real fights; stage 7 records match length |
| 16–17 Dec | Missed punch | Own punches | A miss locks about 0.2 s longer | Locked 0.79 s after a miss, 0.55 s after a hit | PASS |
| 16–17 Dec | Combo window | Follow-up hits on the dummy | Only in the first 1 s of a knockdown | Follow-ups at 0.4 and 0.8 s landed, at 1.2 and 1.5 s refused; protected right after standing, hittable again 0.7 s later | PASS |
| 16–17 Dec | Throw, 3rd hit (66% to 99%) | From the centre | Off from almost anywhere | 56.6 studs or more, or off | PASS |
| 16–17 Dec | Simultaneous punches | Two test fighters punching each other on the server; and me against a test fighter at about 127 ms ping (Studio's 4G network preset), several trials | Both hits count fairly | Arriving together: both go down (a trade). Arriving first: that punch wins and the other is cancelled. | PASS (one trial invalid: pressed 1 s late) |
| 16–17 Dec | Exact draw | Both test fighters touch the water in the same frame | "Draw!", nobody wins | "Draw!"; log "Draw: Test Fighter 1 and Test Fighter 2 touched the water at the same moment"; no win counted | PASS |
| 16–17 Dec | Watch or go back | Knocked out, then the Back to lobby button | Watch the fight, or a fresh character in the lobby | The camera follows a fighter; Back to lobby works and the player stays in the lobby when the match ends | PASS |
| 16–17 Dec | Punch Park | One player | 20 s round from the start button, +1 and +3 targets, personal best, board | All shown; a round is cancelled when the player is called into a match | PASS |
| — | Two or more real players on separate devices; 8 players | — | — | — | NOT RUN: needs Studio's multi-player test or the owner's playtest |
| — | Real phones and controllers | — | — | — | NOT RUN: the owner's part (the agent uses Studio's device simulator) |
| — | Simultaneous punches at 200 ms ping | — | — | — | NOT RUN (127 ms so far): next with stage 6 |
| — | Throws on walking bodies | — | — | — | NOT RUN |
| — | Saved data across play sessions (tutorial done, best scores) | — | — | — | NOT RUN: Studio does not save without API access, which only the owner can turn on |
