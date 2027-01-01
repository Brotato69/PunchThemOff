# Punch Them Off

Roblox party brawler: 2 to 8 players punch each other off an octagon platform over water with a spring glove. Source
lives on disk and is synced into Studio with Rojo. Luau, strict mode.

- `docs/design.md` is the owner's design document and the source of truth for what the game does. Read it first.
- The owner is a game designer, not a programmer: explain in plain game terms, make the technical decisions yourself,
  and tell them how to check each step in Studio.
- The game is built in the ten stages of the design document (six game stages, then four progression stages). Since
  16 Dec 2026 the agent builds and tests every remaining stage itself, one after another, without stopping for the
  owner to test in between; the owner reviews everything at the end. Done: stage 1 (arena), stage 2 (glove),
  stage 3 (damage and knockback), stage 4 (lobby, match flow and Punch Park), stage 5 (falling tiles), stage 6 (HUD,
  effects and sound, with a settings window), stage 7 (data and payouts: coins, XP, the payout pop-up, Punch Park
  coins, the friend bonus and analytics), stage 8 (locker and shop: the cosmetics catalogue and titles, the Locker with
  a live preview, the coin shop, and everyone seeing each other's cosmetics), stage 9 (Battle Pass and quests: the
  30-tier seasonal pass with free and premium tracks, daily and weekly quests, the weekly box, their windows and the
  reward pop-ups), stage 10 (Robux offers: the coin bundles, the coin boost, the premium pass and the three exclusives
  on the shop's Robux tab; each says "coming soon" until the owner makes its product on Roblox, see
  `docs/robux-setup.md`), the weekly wins leaderboard in the lobby, the 17 Dec review changes to the fight (missed
  punches, combo window, stronger first punch), the 18 Dec audit fixes (punch rate limit, credit
  after a reset), the 22 Dec review fixes (a server referee that puts right moving while punching, speed, teleports
  and hanging in the air; Robux purchases that wait for their save without piling up requests; weekly wins that are
  retried; data loops that carry on after an error; the pass knowing its season's dates), the glove clash from the
  owner's design note of 22 Dec (two gloves that meet spring back, and their players hop back unhurt with their arms
  up), the outside reviews of 23 and 24 Dec (punches hit the avatar's real body parts and count from where the player
  really stood and faced; nobody climbs back onto the platform; every match ends; saved data is loaded before a match
  and saved right after it; Studio's Output lists what is left before launch), the Glove Bay shop from the owner's design
  of 24 Dec (`src/client/UI/Shop`; the game draws every picture itself until the owner's art and logo are there), and the
  owner's lobby update of 28 Dec (`docs/codex/RETENTION-HANDOFF.md`, `docs/codex/LOBBY-ART-BUILD.md`): the 64 by 44 stud
  island after the concept picture, drawn by `src/server/Lobby/Art`, the three-punch tutorial, Punch-a-Pop, the hopping
  and golden dummies, new starting rewards, and the analytics of a visit. And the owner's update of the menus and the
  shop of the same day (`docs/codex/UI-SHOP-UPDATE.md`): three lobby buttons (Shop, Locker, Rewards) that wait until a
  new player had the tutorial or a fight, a small gear, and a shop with three tabs. And the owner's wish of 29 Dec that a
  hit shows the moment the glove touches somebody (the screen shows it, the server still decides), and the owner's
  knockout replay of 30 Dec (`docs/codex/KNOCKOUT-REPLAY.md`, `src/client/Replay`): whoever is punched into the water sees
  it again in slow motion, on their own screen only.
  What the reviews found is in `docs/codex/TECHNICAL-REVIEW.md`. The owner's own tests are in
  `docs/testing-checklist.md`.
- Bombastic (https://github.com/Brotato69/Bombastic) is the owner's other game, with the same tooling. Borrow and
  adapt its parts (see the table in the design document); never paste in bomb-specific code.
- `AGENTS.md` and `docs/codex/` hold the working agreement and the outside review of 18 Dec 2026. They were written for
  Codex; Claude follows them too. Log every design decision, with its date and evidence, in `docs/codex/DECISIONS.md`,
  and every check in `docs/codex/PLAYTEST-LOG.md` as PASS, FAIL or NOT RUN; never invent a result.
  `docs/codex/reference/` is historical.

## Layout

| Path | Maps to |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` (`Config.luau` holds every tunable number) |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `world` | Not loaded: the hand-made lobby of 25 to 27 Dec, kept as an archive |
| `Packages`, `ServerPackages`, `DevPackages` | Wally installs (generated, git-ignored) |

`default.project.json` is the game while developing, `test.project.json` the test place, `prod.project.json` the live
game without tests. Tests sit next to the code as `Name.spec.luau`.

## Commands

```sh
bash scripts/setup.sh   # rokit install + wally install + sourcemap + package types
bash scripts/check.sh   # stylua, selene, rojo build, luau-lsp analyze. Run before finishing any change.
bash scripts/test.sh    # Jest-Lua tests in headless Studio
rojo serve              # live sync into Studio (Rojo plugin: Connect)
bash scripts/preview.sh # re-save the see-through arena preview for edit mode after changing the arena
```

After changing how the lobby looks, run `scripts/preview/lobby.luau` in the open place (Studio's command bar or
`execute_luau` in Edit, not while playing): it renews the copy of the lobby that is shown while editing.

## Git

Commit and push to `origin main` automatically after each finished piece of work once `bash scripts/check.sh` passes;
don't ask first. Stage files by name. The `pre-push` hook runs `scripts/check-clean.sh`; never skip it.

## Rules

- Start every file with `--!strict`; annotate parameters and return types. Format with StyLua.
- The server decides hits, damage, knockback and falls. The client only says a punch was pressed.
- Every tunable number goes in `src/shared/Config.luau`.
- The arena is modular: tiles are named `R<ring>S<side>` (ring 1 is the outer rim) and removed through `Arena.removeTile`.
- Use the Wally packages (Vide, Charm, CharmSync, Remo, t, Trove, ProfileStore) instead of hand-written equivalents.
- Never save or publish the Studio place; only the owner does. Dev tools (`DevHooks`, test fighters) exist only in
  Studio.
