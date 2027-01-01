# The cinematic knockout replay

> **Status, 1 Jan 2027: built and tested in Studio, also with two real players.** It began with the owner's package of
> 29 Dec 2026 (`PunchThemOff-Cinematic-Knockout-Replay`) and was for the most part written anew after trying that out.
> `docs/design.md` says what the player sees, this text how it works, `DECISIONS.md` why it is like this, and
> `PLAYTEST-LOG.md` what was tested and what not. Do not apply the package again.

## What the owner asked for (30 Dec 2026)

"I want players to see themselves being punched off the arena in a dramatic, cinematic slow-motion replay."

- The actual final punch from a cinematic side angle, then the player's own body followed through the air in slow motion,
  and a satisfying splash.
- The real avatars, gloves and cosmetics.
- Under 3.2 seconds, with Skip and Watch match, and after it back to the lobby without pressing anything.
- Only for the player who was knocked off. Everyone else plays on at normal speed. No replay when somebody walks off the
  arena or resets.
- The fight, the hits, the rewards and the match stay as they are, and the replay never gets in the way of the next match
  or the controls.

## How it works

1. **Recording.** While a player is in a fight, their own screen remembers the last 1.15 seconds of every fighter within
   30 studs: where each part of the body was drawn, and how the glove was. After a hit on this player it goes on with the
   two it is about, until the player is in the water. Nothing of this leaves the player's device.
2. **The server's word.** The server decides hits and falls exactly as before. When a body that is still down from a punch
   touches the water, and the last thing that happened to that player was a punch of at most 1.65 seconds ago, it sends
   that one player one small message: whose punch it was, where they went in and when. A reset, walking off, a falling tile
   and a glove clash send nothing. The credit for a knock-off (6 seconds) has nothing to do with this.
3. **Good enough to show?** There is only a film when this screen saw all of it: both players before the hit and up to the
   splash, without a gap of more than a quarter of a second, and a splash where the server says it was. Otherwise the
   player simply watches the fight, as always. The film never makes up what was not seen.
4. **The film** (3.15 seconds at most) starts about half a second after the fall:

   | Part | Seconds on the screen | How fast |
   |---|---|---|
   | The stripes sweep it onto the screen | 0.26, half of it over the picture | |
   | The last 0.32 seconds before the hit | 0.52 | 0.62 of the real speed |
   | The hit | 0.22 | almost standing still |
   | The fall | about 1.4 | a third of the real speed; a long fall runs faster in the middle |
   | The splash | 0.88 | |

5. **The picture** is a window of its own over the game (a ViewportFrame), with copies of the two players as they look and
   of the platform as it was at the hit. The copies have no scripts, sounds, tags or physics. The game's own camera, bodies
   and world are never touched, and everyone else's game just goes on. Such a window has no water, sky, shadows or sparks,
   so the replay draws the sea, the clouds, the shadows, the star of the hit, the streaks and the splash itself.
6. **The way out.** Near the end of the film, or after Skip, a wave comes up over it. Behind it the player goes to the
   lobby, with the same request as the Back to lobby button sends, and the wave goes down once they stand there. Watch
   match sweeps the film away and shows the fight. A new body, a new match or the lobby ends the film at once. When
   everyone is about to go back to the lobby, the film runs a little faster, so it is over in time.

## What it puts right, and what is film style

A screen never shows a fight exactly as it was: it draws its own player where they are now, and everyone else a moment
late. Nobody notices in a fight, but in slow motion everybody would. So the film puts four things right:

- **The moment of the hit.** It shows the player where the server hit them, the puncher as they were drawn once the
  picture had caught up with them, and the glove where it touches. They all really were there; the film only shows them at
  the same time.
- **Hanging still.** A body that is hit stands still on a screen until Roblox shows its flight. That part is left out.
- **Loose parts.** Roblox sends every part of a limp body by itself, so now and then an arm is left behind. Every part is
  put back at its joint, and the path through the air is made even.
- **The water** holds the body where it goes in.

One thing is film style. In the fight a body flies off as stiff as it stood. In the film it leans back (up to 58 degrees)
and its arms, legs and head stay behind a little. `leanDegrees = 0` and `trail = 0` take that away.

The film does not show other fighters, tiles that fall after the hit, the lobby, or damage numbers.

## Where it is

| File | What it does |
|---|---|
| `src/shared/Config.luau`, `knockoutReplay` | Every number, each with its explanation. `enabled = false` switches all of it off: nothing is recorded or sent |
| `src/client/Replay/KnockoutReplay.luau` | Decides when there is a film, and ends it. One a match at most |
| `src/client/Replay/ReplayRecorder.luau` | The recording |
| `src/client/Replay/ReplayVisuals.luau` | The copies of the players and the platform |
| `src/client/Replay/ReplayView.luau` | Plays the film: the bodies, the gloves, the sounds, the stripes and the wave |
| `src/client/Replay/ReplayScene.luau` | The sea, clouds, shadows, star, streaks and splash |
| `src/client/Replay/ReplayScreen.luau` | The bars, the words and the buttons |
| `src/shared/Game/ReplayRules.luau` | Which moments are shown, whether a recording is good enough, and how fast the film runs |
| `src/shared/Game/ReplayFilm.luau` | Makes the film out of a recording, with the hit put right |
| `src/shared/Game/ReplayPose.luau` | Puts the bodies together at their joints, and gives them their swing |
| `src/shared/Game/ReplayCamera.luau` | Where the camera is: beside the punch, along with the fall, low over the water |
| `Elimination`, `HitLog`, `main.server`, `Net` | The server's word |
| `GloveView`, `GloveRig`, `PunchClient`, `Sfx` | How a glove is drawn right now, a glove that can be put anywhere, and sounds that play slower, for this player alone |
| `main.client` | While the film plays, the HUD and the camera of the game wait |
| `src/shared/Character/Ragdoll.luau` | A limp body keeps its middle when it goes into the water. This shows outside the film too |

The rules, the film, the bodies and the camera are plain arithmetic in `src/shared/Game`, each with its own tests.

## Different from the package

- **It recorded too short.** Tried as delivered, no film showed after a knock-off. The server's word comes about half a
  second after the hit, when the player's own screen still draws them in the air above the platform. The recording stopped
  there, and then its own check refused it. Now it goes on until the splash on that screen.
- **The camera** turned around the player at a fixed distance. Now it stands beside the punch, follows the fall and ends
  low over the water, with the puncher on the platform in the background. It keeps clear of what is left of the platform,
  stands further back on a phone, and makes room for very tall players.
- **The bodies** fell apart in slow motion, and the glove went through players who ran into the punch (see above).
- **The copies keep their joints.** The package's checklist wanted none, but without them hoodies and trousers do not fit
  the body. Every part of a copy is anchored, so the joints hold and move nothing.
- **The look:** the stripes, the wave, the star in the puncher's hit effect with their comic word, the crown-shaped splash
  in the player's own splash effect, and buttons in the style of the HUD.
- **The line at the top** also says who won when the punch decided the match, because the film lies over the winner's name.

## Numbers to try first

All in `Config.knockoutReplay`.

| To change | Number |
|---|---|
| How slow the fall is | `flightSpeed` (0.33 is a third of the real speed) |
| How long the hit stands still | `holdSeconds` |
| How long the whole film is at most | `maxPresentation` (the owner's limit is 3.2) |
| How much the body leans and swings | `leanDegrees`, `trail` |
| How close the camera is at the punch | `punchTall`, `punchRoom` (smaller is closer) |
| How close it is at the splash | `landingAway` |
| How low and slow the sounds are | `soundSpeed` |

## Known limits

- It is as good as what the player's own screen saw. On a very slow device or connection it can happen that there is no
  film.
- A body with more than 180 parts is not recorded, so there is no film with that player in it.
- Roblox's own sound of a body that dies is also heard with the Sound effects switch off. That was so before the replay.
- The sounds were checked by which ones play and when, not by ear.

## Later, if the owner wants it

The package proposes to compare a while with and without the replay: how often there is a film, how often it is skipped,
how soon players are back in the lobby, and how many play a second match. Nothing of that is counted now.
