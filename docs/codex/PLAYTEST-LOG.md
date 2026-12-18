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
| 18 Dec | Static checks after stage 6 | bash scripts/check.sh | All pass | All pass | PASS |
| 18 Dec | Unit tests after stage 6 | bash scripts/test.sh | All pass | 224 of 224 in 27 suites (34 new: feed lines, the sound list, hit size and loudness, damage tag colours, HUD size, the settings switches, the alive counter) | PASS |
| 18 Dec | Every sound loads | All 9 sounds in SoundSpots and the music, in a playtest | All load and play | All loaded: Tick 0.45 s, Go 0.48 s, Win 7.26 s, Whoosh 0.65 s, Boing 0.57 s, Hit 0.58 s, Splash 3.61 s, TileWarning 4.07 s, TileDrop 2.08 s. The music (204 s, looping) fades in to its volume of 0.35 over 3 s. | PASS |
| 18 Dec | Sounds come from where things happen | The game's own listener on the camera | Each world sound heard once, louder close by | The game's listener follows the camera. Roblox's default listener is in another group and does not hear the game's sounds, so nothing plays twice. | PASS |
| 18 Dec | A fight's sounds and effects, in order | Fights against the test fighters, every sound and effect timed on the player's screen | 3-2-1 ticks and GO; per punch a whoosh and a boing, and on a hit a flash, thud and burst; a splash where a body lands; the tile warning, then the drop; the win jingle | Ticks 1 s apart, then GO. The whoosh on the press and the boing 0.25 s later. On a hit: the white flash, the thud (louder for bigger hits: volume 0.48 for a first hit, 1.04 at 183%) and the burst (3.55 studs wide for a first hit, 8.16 studs at 183%). Splashes with a foam ring at the water's surface (y = 12) where bodies landed. The tile warning, then the drop sound 3.00 s later. The win jingle when the winner's name showed. | PASS |
| 18 Dec | Hit burst look | Screenshots of bursts | A yellow star with an orange middle, a ring and sparks | Shown as planned | PASS (first version FAIL: a burst drawn on top of everything did not show at all in Studio; drawn in the world it shows. Fixed the same day.) |
| 18 Dec | No comic word without a comic text set | Punch the training dummy | Star, ring and sparks, no word: the design's comic text slot starts empty (the words come with stage 8) | Exactly that. The first version showed a word on every hit and was changed to follow the design. | PASS |
| 18 Dec | Hit feel on the camera | Peak zoom and shake measured on the player's screen | The player who was hit feels all of it, the puncher 40%; afterwards the camera is back exactly as it was | Puncher, a hit of size 1.85: zoom 3.66° (planned 3.70), shake 0.67 studs (0.67). Puncher, the training dummy hit to 66%: 1.29° (1.33), 0.24 studs (0.24). Hit by a test fighter (first hit, size 0.35): 1.72° (1.75), 0.32 studs (0.32), for 0.37 s (0.37). Field of view back to 70 and camera offset back to 0 every time. | PASS |
| 18 Dec | Screen shake switch | Switch it off, then get hit | The camera does not move | It did not move | PASS |
| 18 Dec | Settings window | Open it and flip each switch | Each switch shows ON or OFF and works at once | Music off: the track fades out and pauses; on: it fades back in. Sound effects off: every effect silent. The server stored each change (log: "… turned Music off"). | PASS |
| 18 Dec | Kill feed and out banner | Knocked off by a test fighter; test fighters knocked off | A feed line for every knock-off; the knocked-off player sees who did it | Feed: "Test Fighter 1 knocked Test Fighter 2 off!"; banner: "TEST FIGHTER 1 KNOCKED YOU OFF!"; lines leave after 5 s | PASS |
| 18 Dec | Alive counter and damage tags | Screenshots during fights | The counter during the 3-2-1 and the fight; tags coloured by damage | "N PLAYERS LEFT" shows during the 3-2-1 and the fight, below the banner when one shows. Tags white at 0%, yellow at 33%, orange at 66%; they pop when they grow. | PASS |
| 18 Dec | HUD on a short screen | Studio's game window, 1530 × 353 pixels (as short as a phone held sideways) | Everything fits | The HUD scaled itself to 0.7; banner, buttons, tutorial, counter and feed fit | PASS |
| 18 Dec | A punch at 200 ms ping | Studio's network simulator, 100 ms each way (measured ping 204 ms) | The whoosh at once, the hit's effects when the server's answer arrives | Whoosh at the press; burst and thud 268 ms later; the splash 0.9 s after that | PASS |
| — | Match length with real players (target 60–90 s) | — | — | — | NOT RUN: needs real fights; stage 7 records match length |
| 16–17 Dec | Missed punch | Own punches | A miss locks about 0.2 s longer | Locked 0.79 s after a miss, 0.55 s after a hit | PASS |
| 16–17 Dec | Combo window | Follow-up hits on the dummy | Only in the first 1 s of a knockdown | Follow-ups at 0.4 and 0.8 s landed, at 1.2 and 1.5 s refused; protected right after standing, hittable again 0.7 s later | PASS |
| 16–17 Dec | Throw, 3rd hit (66% to 99%) | From the centre | Off from almost anywhere | 56.6 studs or more, or off | PASS |
| 16–17 Dec | Simultaneous punches | Two test fighters punching each other on the server; and me against a test fighter at about 127 ms ping (Studio's 4G network preset), several trials | Both hits count fairly | Arriving together: both go down (a trade). Arriving first: that punch wins and the other is cancelled. | PASS (one trial invalid: pressed 1 s late) |
| 16–17 Dec | Exact draw | Both test fighters touch the water in the same frame | "Draw!", nobody wins | "Draw!"; log "Draw: Test Fighter 1 and Test Fighter 2 touched the water at the same moment"; no win counted | PASS |
| 16–17 Dec | Watch or go back | Knocked out, then the Back to lobby button | Watch the fight, or a fresh character in the lobby | The camera follows a fighter; Back to lobby works and the player stays in the lobby when the match ends | PASS |
| 16–17 Dec | Punch Park | One player | 20 s round from the start button, +1 and +3 targets, personal best, board | All shown; a round is cancelled when the player is called into a match | PASS |
| — | Two or more real players on separate devices; 8 players (including seeing and hearing each other's punches, hits and splashes) | — | — | — | NOT RUN: needs Studio's multi-player test or the owner's playtest |
| — | Real phones and controllers (including the settings window and AFK button with a controller) | — | — | — | NOT RUN: the owner's part |
| 18 Dec | Simultaneous punches at 200 ms ping | The same lag; a test fighter punches the moment my punch reaches the server, or 50 ms later; 3 trials | Arriving together: both go down (a trade). Arriving first: that punch wins and the other is cancelled. | Together, 4.5 studs apart: both down 6 ms later (the gloves already touch). Together, 9 studs apart: both down 0.105 s later. Fighter 50 ms later: only the fighter went down (after 0.088 s); its punch was cancelled. | PASS |
| — | Sounds and music by ear | — | — | — | NOT RUN: the agent cannot listen. The owner should, and swap any sound they dislike (see SoundSpots.luau; the music is in Config.music). |
| — | Studio's device simulator | — | — | — | NOT RUN: it changes Studio's own device, graphics and memory settings and only the owner can close it, so the agent left it alone. The short game window stood in for a phone held sideways (see "HUD on a short screen"). |
| — | Throws on walking bodies | — | — | — | NOT RUN |
| — | Saved data across play sessions (tutorial done, best scores, settings switches) | — | — | — | NOT RUN: Studio does not save without API access, which only the owner can turn on |
