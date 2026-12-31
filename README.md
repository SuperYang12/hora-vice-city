# Hora de Vice City — v0.1.0 prototype

## Current version: 0.6.0 Hora Studio

- Ctrl+Shift+I opens the in-game dance studio. Arrow keys select/change; Enter starts or stops; Backspace closes.
- Choose 4–12 dancers, Moldovenească (Câmpulung-inspired) or Petrecere, and tempo 90–170 BPM. Stop before changing settings.
- Runtime files for this version: `scripts/hora_ensemble.luau`, `scripts/lib/hora_core.luau`, `scripts/lib/hora_rig.luau`, `scripts/lib/hora_choreo.luau`. The older H/U/J experimental hotkeys remain separate.
- [Cultural references and choreography adaptation](docs/HORA-CHOREOGRAPHY.md). [Development journal](DEVELOPMENT.md). No copyrighted music or third-party game assets are bundled.
- Offline: 11/11 lifecycle tests, 5/5 choreography tests, 5/5 Python grip geometry tests, clean compilation, clean strict VISE validation. v0.6.0 still needs visual gameplay testing.

The sections below retain the original prototype history.

A separate story-mode filming mod for the **"De ce ești încă în Chapter 3? / Ce fac eu:"** gag. It creates eight pedestrians in a circle on an open beach in front of the player and starts the whole group together. This package is independent from Cinematic Lyrics and doesn't modify game files, saves, weather, the radio, or trainer settings.

## Controls (VISE 1.2.2, build 1.0.2.1)

- Stand on foot on **flat, open sand**, facing the intended center of the shot.
- **Ctrl+Shift+H**: create / stop the original four-second, eight-count experimental dance loop.
- **Ctrl+Shift+J**: create / stop the circle with the verified in-game Latin dance scenario instead.
- Move the camera around the circle. Stop with the same shortcut; only the eight owned NPCs are removed.
- The module stays idle when not filming. No music is included or fetched.

The custom animation has original joint motions, not a reconstruction of copyrighted animation or music. Bone-local axes, posture, the appearance of adjacent hands, exact footwork, visual phase alignment, and actual frame rate have **not** been verified in game. The stock fallback is a circle of dancers, not a claim that GTA's Latin scenario is an authentic Romanian hora. Confirm that the group is visible and stable, then tune the original pose from footage. We deliberately don't force player movement or auto-start filming.

## Installation (when the PC is connected)

With the game closed, copy only the three runtime files to the matching relative paths within the existing VISE runner:
- scripts/hora_vice_city.luau
- scripts/lib/hora_core.luau
- mods/stream/addon/hora_vice_city.zcd

The other files are source, documentation and tests. Do not copy reference SDK source. If custom streaming doesn't load, use Ctrl+Shift+J. Remove only the three added files to uninstall. Stop the group before a hot reload or changing saves.

## Offline validation

- 11/11 simulated lifecycle and geometry tests passed in Luau.
- Strict VISE native validator: 0 errors, 0 warnings.
- Luau compiler validated both script files; pure core type check passed.
- Original .zcd inspected successfully: 81 frames, 4.0 s, 13 rotation tracks.
- Actual game / controller / performance / calibration outstanding: the Windows PC was offline.

## Live acceptance checklist

1. Back up or verify no pre-existing files with these exact names. Install only the runtime allowlist with game closed.
2. Start Story Mode, choose flat open sand away from mission actors, walk toward the sea-facing shot. Turn off conflicting HUD/trainer, do not change game save.
3. Test stock fallback first: 8 distinct group members facing inward; group spawns without stalls, all tasks issued on one tick; Ctrl+Shift+J removes only the owned actors.
4. Test custom loop, first on the group. Verify standing height/heading, natural feet, side steps, arm extension, and no broken poses. If any animation fails, stop and use the fallback. Refine animation bone axes and spacing after a recording. Hand contact is a future calibration step, not a verified feature.
5. Check hotkey idles, repeated start/stop, stop during pending spawn, camera movement, walking away and no new ambient removals. Avoid a save reload while creating actors. Compare FPS on the same scene with no group and with 8 dancers.
6. Only after acceptance, film 6–10 seconds of the gag from the boardwalk to the circle and use the user's own authorized audio in post.

## Sources

Pinned primary references: [VISE v1.2.2](https://github.com/letilav0/VISE/releases/tag/v1.2.2), [tracked spawn API and native recipes](https://github.com/letilav0/VISE/blob/v1.2.2/docs/luau-cookbook.md), [custom animations](https://github.com/letilav0/VISE/blob/v1.2.2/docs/custom-animations.md), [ped catalog](https://github.com/letilav0/VISE/blob/v1.2.2/plugins/vise-menu/src/ped_catalog_data.hpp), [scenario catalog](https://github.com/letilav0/VISE/blob/v1.2.2/plugins/vise-menu/src/scenario_catalog.hpp). No game data or third-party executables are distributed.

## Player participation (v0.7.0)
In the Studio choose Participation: `Eu + NPC-uri` or `Eu + celalalt protagonist`. Start on foot, on a clear flat beach, away from story missions. Leave movement controls untouched while the circle forms. Your actual protagonist is a borrowed actor, and if selected the other protagonist is a newly tracked NPC copy. Stop through the menu or use Ctrl+Shift+End for emergency player release. No save operations or character switching performed by the script.

## Festival mode (v0.8.0)
Select 4–50 dancers; PageUp/PageDown on the dancer row changes count by five. 50 is selected for first festival test. Find a flat, open area at least 22 m across. Larger formations prepare and update in batches; wait for the progress indicator. This is intentionally experimental on low-FPS hardware.

## Stage and band experiment (v0.9.0)
Ctrl+Shift+B toggles an independent stage and band; see [stage controls and validation](docs/HORA-STAGE.md). Existing circle controls are unchanged. Stage and musicians require in-game verification.


## v0.10.0 Visual-only festival (current)
Ctrl+Shift+I opens the seven-row Festival Studio. Start/stop the visual stage independently of the 4-50 dancer circle; owned festival NPC speech is suppressed. No radio manipulation, no audio included. Select headphones normally in the game.

