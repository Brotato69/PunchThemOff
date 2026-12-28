# Punch Them Off — retention and game-loop implementation
> **Status, 28 Dec 2026: merged, built and tested in Studio, also with two and three real players.** This is the text that
> came with the owner's package. Where the game differs from it, `docs/design.md` counts and `DECISIONS.md` says why. What
> was tested of section 5, and what not, is in `PLAYTEST-LOG.md`.

**28 December 2026 — Yannick Versteeg / ChatGPT handoff for Claude in T3 Code**

Source base: Brotato69/PunchThemOff main, commit 41063a3ea3e89895bddb32307e52de124ff4f2d4 (25 Dec 2026). This is an offline source snapshot, with real Luau changes integrated. No GitHub push, Roblox publication or live profile edits were made.

## 1. Why the loop changes

The arena's short skill-based fight already provides a good core loop: punch opponents, build damage, knock them off, survive disappearing tiles. The concern is what happens *around* that loop: a new player must find the fun quickly, a player alone or eliminated must have something to do, and a completed match should lead immediately to another goal rather than a dead stop.

New flow: **Join → three satisfying practice punches (optional) → play in an active lobby while waiting → real arena fight → result and cosmetic goal → next match.** No new arena abilities or pay-to-win effects. The main progression is still matches, the collection, quests and the existing Battle Pass.

## Visual lobby reference

![Glove Bay concept](reference/Glove-Bay-Lobby-Concept.png)

The owner asked to include this exact concept image for Claude and requested code to build it. The integrated procedural `src/server/Lobby/LobbyArt.luau` and related visual changes now provide a first in-engine approximation. See [LOBBY-ART-BUILD.md](LOBBY-ART-BUILD.md) for the visual implementation and Studio steps. Use it as the visual reference when polishing Glove Bay: bright turquoise ocean, a compact sandy island, blue left-side pop field, wooden pop rims and scoreboard, red/golden pop characters, colorful hopping dummies, glowing rare dummy, clear right-side spawn/tutorial area, and palm trees, flowers, flags and bunting around the edges. Keep decoration out of player paths. The actual code/config and owner decisions govern positions, collisions, counts, rewards and timing. The illustrative arena ropes, example usernames and leaderboard scores are not features or data to copy. No new arena mechanics, increased island size, Dodge activity, or unnecessary UI should be introduced to match the image. Existing game artwork may be retained or adapted to this visual direction; no new paid assets or third-party branding are required.

## 2. What is implemented

**Owner clarification (28 Dec, revised package):** Do not expand or move the island. Remove the separate Dodge minigame and use its space for Punch-a-Pop. The inspected 25 Dec GitHub base has no Dodge module, UI, model, event or reward logic; the revised snapshot implements the single-pop-field layout and contains no Dodge implementation. If the owner’s current local T3 Code/Studio project has newer Dodge code or placed assets, remove that activity’s dedicated startup, remotes, HUD, scoring/timers, rewards, and geometry when merging. Do not delete shared combat/movement logic or existing player progression data. The original source and live place are not modified by the archive.


| Area | Behavior | Source |
|---|---|---|
| First player experience | Assigned dummy six studs in front; two small recoils and 33%/66% damage, third launches at 99% toward water, then one-time 25 coins and progress HUD. Match selection takes priority. Existing tutorial-completed profiles do not repeat it or receive a retroactive award. | TrainingDummy, Spawner, LobbyActivityRules, Hud, PlayerProfile |
| Lobby | Original 64×44 stud island at its original center; entire 32×44 left half is Punch-a-Pop. Normal spawn, roaming area and weekly wins board on right. Eight spaced tutorial stations along right waterfront, facing outward. No Dodge minigame. | Config, Lobby, LobbyLayout |
| Punch-a-Pop | 24 stationary holes in a shared 4-column × 6-row grid. On entry auto-start personal 20-second round; no button. 5 active targets for one player, +2 per additional participant up to 24. Targets stay visible 2.2 s, 12% randomly golden, 3 points vs ordinary 1. First valid server hit claims a pop. Targets respawn; score and board remain. Partial round paid on match start/leave. A running timer continues if you briefly exit. After 3 s cooldown, standing in the field starts the next round. | PunchPark, LobbyActivityRules, ParkRules, ParkHud; deleted old moving target renderer |
| Hopping dummies | Four server-controlled non-attacking practice bodies roam and jump. Normal credited knock-off pays 2 coins. A glowing golden one appears sometimes; all recent contributors earn 10 coins once on defeat and finisher earns 15 more. No award when it expires or falls uncredited. Normal respawn delay 2 s. | LobbyDummies, LobbyActivityRules, Dummy, main.server |
| Match loop | Countdown 15 → 10 s once eligible players are ready; keep two-player minimum and eight-player maximum, arena mechanics unchanged. Match participation coins 5 → 15, with XP unchanged at 5. All other payout rules unchanged. | Config, Payout |
| Post-match feedback | Existing reward card adds placement, seconds alive, successful hit contacts, knock-offs, and cheapest unowned coin cosmetic goal (or affordable item). Automatically dismisses; does not gate next match. | PayoutService, PayoutPopup, Net, Hud |
| Analytics | Recurring session journey funnel with real GO start, independent tutorial/activity events, wait and early exit measurements, economy sources and match hit count. | Analytics, GameAnalytics, main.server |

## 3. Starting economy (delegated tuning, not measured balance)

- Tutorial: 25 coins once, not subject to daily practice cap.
- Punch-a-Pop: 1 coin per 3 points (round down), maximum 5 coins each 20-second round; red = 1, gold = 3.
- Normal dummy: 2 coins per credited knockout. Golden dummy: +10 per contributor with a hit in the past 25 s, +15 to last valid hitter, provided that hit was within 8 s of falling. Golden spawn interval 120–210 s and lifetime 45 s. Finisher therefore gets 25 before any cap, with helpers sharing the opportunity.
- Repeatable practice activities share a persisted **75 coins per player per UTC day**. Existing park payment data fields are reused so the cap is not reset when a player rejoins or moves servers. No lobby XP, arena knock-off counts, wins, quests or match stats. No lobby-player PvP. All reward and scoring checks are on the server.
- Arena: 15 coins for participating, 5 XP; same 5 coins/XP per complete 10 seconds, 10 per knock-off, 40/20/10 placements, first match +50, first match of day +25, existing friend/boost rules. Do not inflate other rewards unless playtest data shows a need. Compare coins earned per minute (excluding first-time bonuses) and time to first cosmetic.

## 4. Analytics checklist

Separate Roblox's built-in metrics from the custom instrumentation. No dashboard data has been retrieved. Measure the baseline release and the new build across comparable acquisition sources, device types, player age cohorts and server populations. Do not infer success from a small sample.

| Metric / question | Where to check |
|---|---|
| D1 and D7 retention, average session time, engagement, acquisition | Creator Dashboard built-in engagement/retention/acquisition reports |
| Early exits / bounce | Define operationally: sessions leaving before first fight GO, and sessions exiting in ≤30s/≤60s after join. Not an asserted built-in metric name. Use funnel and session exit events; compare denominators and separate loading from lobby exits. |
| Join → playable → first fight GO → first match ended → second fight GO → second match ended | Custom recurring funnel SessionJourneyV2; steps recorded with one session ID per join. First match ended means still on server when result is paid, including early eliminated players who stay. |
| How long before playable, first punch, first successful hit, first fight | TimeToPlayable, TimeToFirstPunch, TimeToFirstHit, TimeToFirstFight; first punch/hit timers are after playable, first fight timer is from join. TimeToPlayable distinguishes profiles with no prior matches. |
| Does the lobby work? | PopulationAtJoin, PopRoundStarted, PopRoundScore (Time/Match/Left), TutorialThreeHits, LobbyDummyDefeat (normal/golden; finisher/assist). Optional activities are separate rather than required steps in a linear funnel. |
| Does an eliminated player return? | EliminationToNextFight, FightsPerSession, MatchesInARow, LeftMatch, SessionExitSeconds (Loading/BeforeFirstFight/Eliminated/AfterFightStart). |
| Does a player progress? | Economy sources TutorialThreeHits, PunchPark, LobbyDummyKnockOff, GoldenDummyAssist/Finisher, MatchPayout; existing cosmetic purchases and Battle Pass events. TimeToFirstSessionCosmetic measures first coin purchase in that session. |
| Does combat remain fair? | PunchesThrown, PunchesMissed, GloveClashes, KnockOffs, MatchLength, PutRight. |

Roblox funnels can count skipped earlier steps as completed: do not insert optional practice or shop tasks into SessionJourneyV2. The historical onboarding funnel should not be compared directly with the new recurring definition; legacy funnel helper remains but this build sends the versioned session funnel. Studio records analytics in Output; published staging servers are needed to verify dashboard ingestion. PlayerRemoving events may be missed during abrupt shutdown; treat exit instrumentation as directional, not a perfect census.

Suggested first checkpoints: at least one successful punch within the first 10–15 seconds **after playable** where possible, lower pre-first-fight exits, higher first-to-second-fight conversion, higher new-player D1 retention. Targets are hypotheses; do not claim uplift yet. If a lone player has fun but cannot find a second fighter, server population/matchmaking remains a distinct constraint.

## 5. Test gates for Claude

- Run repository toolchain setup and all static/build checks, then tests with Studio. Do not skip any failure. Confirm identical base context if merging instead of using the snapshot.
- Start Local Server with 1, 2 and 8 real clients (not Studio test fighters for first-experience testing). New profile: punch immediately with PC, touch and gamepad; check exactly 33/66/99, third throw, +25 once, reconnect persistence. Two new players cannot steal tutorial hits. Joining just before a match must not delay it. Existing players never get assigned a completed tutorial.
- Test returning, character reset, falling into water, disconnect during tutorial and round; check no duplicate coins, lingering models or accidental match statistics.
- Check the original island is 64×44 studs and its center is unchanged; the left half contains all 24 pop holes, no Dodge features, and no UI or objects unrelated to Punch-a-Pop. All 8 tutorial stations, the spawn, roaming bounds and weekly wins board stay on the right. Check avatar clearance in the tighter layout.
- Test shared pop rounds: enter without punching, two players hit same pop, only one scores; check random/visible/golden score, cooldowns, movement beyond field, partial settlement at Intro. Confirm no park reward HUD overlaps match GO or mobile buttons. Old park best record is retained (new scoring makes historical records non-comparable).
- Observe roaming NPCs: jump/path accuracy, floor boundaries, server ownership, respawn, normal/rare payouts, assists, last-hit expiry, no payout when rare despawns. Avoid excessive CPU/replication load. Check daily cap including two activities, leaving/rejoining and day rollover.
- Validate match reward lines and summary at elimination/win/draw, participation 15 coins/5 XP, first match bonuses remain; shop/quests/pass/spectate/AFK should behave exactly as before. Inspect on real portrait/landscape mobile and PC.
- Compare real two-player high-ping punch targeting before/after. Verify no real fighter hits from the lobby and no lobby dummy joins a fight or attacks players.
- Confirm Creator Dashboard staging events including GO, no bogus completed optional step, custom fields, actual coin balances and session exit behavior.
- Verify Roblox place MaxPlayers is set to the intended eight-player server size before launch. The baseline notes an existing setting of 60 that can starve later arrivals; this ZIP cannot change a Creator Dashboard setting. Tutorial stations cover eight concurrent untrained players. If keeping larger servers, first design fair match selection and expand tutorial station capacity.
- Runtime island/targets are created by code. Validate their compact footprint and any separately placed custom lobby art in Studio before using detailed art.

## 6. Deliberately not changed or not yet verified

This source update includes a procedural first visual pass based on the concept (palms, flowers, flags, sandstone, field markings, styled pop models, scoreboards and dummy badges/progress). The result is not yet a Studio-verified or polished reproduction of the concept image; mesh detail, lighting, extra textures, colors and sounds can be refined during testing. Golden cosmetic/title idea, discovery thumbnail and icon testing, friend invitations, additional shop funnel steps, deeper re-engagement missions and any arena variations are future decisions. Existing store items, prices, quest rules, abilities, anti-cheat, match size and monetization remain intact. No protected assets are added.

Do not publish directly from this handoff. Fix any failing checks, record device/multiplayer results in PLAYTEST-LOG.md, validate against the owner's intended experience, then ask Yannick to review the Studio game.
