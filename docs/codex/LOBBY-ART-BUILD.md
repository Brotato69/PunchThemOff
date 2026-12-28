# Glove Bay — Visual design implementation

> **Status, 28 Dec 2026: built and tested in Studio.** This is the text that came with the owner's package. The first
> approximation it describes was drawn anew to come closer to the concept picture. What is different now:
>
> - `LobbyArt.luau` only says where everything stands. The drawing is in `src/server/Lobby/Art/`: `Island` (sand, cliffs,
>   foam, field, holes, spawn ring), `Plants`, `Props` (flags, bunting, counter sign), `Figures` (pops, dummies), `Emblem`
>   (the glove on flags and shirts) and `Shapes` (colours, and parts that are cut and joined while the server starts).
> - The holes look deep and the pops rise out of them. Each screen moves the pops itself (`src/client/Lobby/PopView.luau`);
>   the server only says until when a pop is up, and still decides every hit.
> - What comes between a player and their camera turns see-through (`src/client/Lobby/SeeThrough.luau`).
> - Known differences from the picture: the game's glove instead of the Roblox logo in the spawn ring, the game's own
>   arena, higher cliffs (the water stays where it was), flat-faced leaves and rocks, and slightly paler water.
>
> Sections 3 and 4 still hold for every change to the artwork.

Use [the exact owner-reviewed concept image](reference/Glove-Bay-Lobby-Concept.png) as the target aesthetic. This package contains actual procedural Roblox Luau for the visual layer, not just a description. It runs with the existing Rojo project when the server starts, without importing the PNG as a decal, creating a new place, or requiring third-party models, textures or asset IDs.

The artwork is a **first in-engine approximation** made out of original Roblox primitives and existing avatar rigs. Refine the geometry, color and lighting in Studio to reach the concept's polished look; the image itself is not a screenshot of the running code.

## 1. What is generated

| Part of the concept | Implementation | What remains to polish |
|---|---|---|
| Compact sandy island with sandstone edge | Existing 64×44 playable floor, new decorative sandstone cladding within that footprint | Organic cliff silhouette, subtle texture, lighting/foam if desired. Keep actual water level, land collision and island center unchanged. |
| Blue Punch-a-Pop ground | Opaque turquoise marking across the entire 32×44 left half; white perimeter lines | Match color, texture and contrast on phone. |
| Twenty-four holes | 4×6 existing grid; layered, circular timber-colored rims with dark inner disks | Beveled rim models/textures; the holes are visual illusions on a continuous floor so players never fall in. |
| Red and golden pop characters | Rounded 3D faces, sleeve to the hole, eyes/brows front and back; gold color and visible-only gold highlight | Optional artist-created meshes that use the same visual center and preserve original server hit detection. Current targets switch immediately between up/down to avoid a visible animation lagging valid hit state. |
| Wooden scoreboards | Timber backing, frame rails, posts/feet and header, using the existing live data labels | Match lettering, contrast and trim to concept. Keep actual scores, never copy the example names/scores. |
| Tropical decorations | Four segmented curved palms and frond crowns, flower clusters, red flags with original glove icon, bunting at the perimeter | Refine art at the shoreline; do not obstruct movement or camera. |
| Spawn | Cream segmented circular floor mark over existing spawn position | Check contrast with sand, no Roblox logo copied. |
| Hopping dummies / golden dummy | Existing rigs, gameplay, rare glow and colors preserved; new original glove badge on their torso | Artist may refine apparel or face as visual-only changes, without enlarging bodies or modifying hit detection. |
| Three-punch tutorial | Existing personal dummy and match priority; world-space sign shows the same validated hit count and "KNOCK-OFF!" after the final hit | Adjust size/distance to avoid HUD clutter. The tutorial is still optional. |

## 2. Source map for Claude

- `src/server/Lobby/LobbyArt.luau`: art builder, palette, decorations, pop rims/model/appearance, dummy badge and tutorial counter.
- `src/server/Lobby/Lobby.luau`: creates the original playable island and its independent art folder. The original sand floor and spawn pad remain the real colliders.
- `src/server/Lobby/PunchPark.luau`: attaches the visual pop assemblies to the existing authoritative target models. The same 24 logical targets, hit center, hit radius, score, first-hit claim, round timer and daily caps are unchanged.
- `src/server/Lobby/Signboard.luau`: common sign styling; existing leaderboard code still writes into the same labels.
- `src/server/Dummies/LobbyDummies.luau` and `TrainingDummy.luau`: display badges/progress using existing server state. No additional hitbox parts or rewards added.
- `src/server/Lobby/LobbyArt.spec.luau`: tests decorative physics flags, floor size, pop pivot, highlight cleanup, UI-only dummy decoration and real leaderboard labels.
- `src/shared/Config.luau`: original approved game logic/layout numbers; this visual pass does not change it.

The generated `Workspace.Lobby.GloveBayArt` folder and the relevant child models are regenerated each server start. Don't manually copy them into the live place as duplicates. To create edited, persistent assets later, work within the project's Rojo asset ownership and confirm that the generator does not duplicate those same assets.

## 3. Build and verify in Roblox Studio

1. Extract the package; in T3 Code, open the whole project folder. Use the existing Git Bash/Rokit/Wally setup: `bash scripts/setup.sh`.
2. Run `bash scripts/check.sh` and `bash scripts/test.sh`. Fix failures before proceeding. The offline handoff only checked formatting and structural builds, not Studio.
3. Start the project's normal Rojo serve process (`rojo serve`) and connect Studio via the Rojo plugin. Open the owner's existing development place, **not the published game**.
4. Start Play (or a local test server with 2–8 clients). The server creates the visual island automatically. In Explorer, expand Workspace → Lobby → GloveBayArt. Look around the full island from a high camera above the spawn area, facing the arena; compare the screenshot against the supplied reference.
5. Check on a smaller mobile screen. Approach every outer hole, run between holes, pursue a roaming dummy, and complete the three-hit tutorial. Check that the entire left field starts the same timer, gold pops remain gold only while active, the scoreboard displays real values, and all art disappears with its parent instead of accumulating.
6. Visual quality: verify palm proportions, colors and leaf shape, pop eyes from both directions, the gold character's visual clarity, board text size, and whether decoration obscures the camera. Art must not create collision, touch triggers, hit targets, or an alternate walkable path over water.
7. Once visual placement is approved, optimize (e.g. original mesh assets or reduce repeated static pieces) if Studio Mobile/Device Emulator or performance stats show a problem; avoid adding textures, particles or permanent Highlights blindly. Never add decorative colliders or alter server hitbox geometry.
8. Send Yannick screenshots from the same overview and from player eye level, a short video if possible, and a list of any deviations that still need art work. Do not publish without approval.

## 4. Visual constraints

- The island remains exactly 64×44 studs and its original center; the whole left half is one large Punch-a-Pop. No Dodge minigame, no enlarged island, no new arena or fences/ropes from the illustration.
- Keep the play lanes free. Palm leaves may overhang above head height, but decorations are never usable as platforms; the water boundary and arena remain untouched.
- No changes to the earlier tutorial, rewards, match countdown, cosmetics, physics, progress/analytics or monetization solely to match art. Real leaderboards and tutorial counts are live data.
- Prefer the supplied concept's cheerful saturated tropical palette, clean geometry, legible signs and open right side; do not treat illustrative landscape proportions as a new layout specification.
- The art implementation is generated with anchored, non-colliding, non-queryable, non-touchable decorative parts. No extra physics is added to dummies or targets.
- If the owner's existing place has custom art already, merge rather than blindly replace. Do not create duplicates or destroy any authored art you did not explicitly identify as the replaced lobby art.

## Prompt for Claude (visual implementation)

Read `AGENTS.md`, `CLAUDE.md`, `docs/design.md`, `docs/codex/RETENTION-HANDOFF.md` and this file. Examine `docs/codex/reference/Glove-Bay-Lobby-Concept.png` closely. The package already implements the lobby's visual layer in Luau. Run it in the owner's development Roblox Studio place, compare the actual visual result to the image and refine the art to match its tropical style as closely as possible without compromising readability, mobile performance, or existing gameplay. Use the included modular code; do not rebuild the game or change the island footprint, mechanics, timings or reward values. Preserve all previous work, fix test failures, and report exactly what was tested and what remains. Do not publish.
