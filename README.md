# Hora de Vice City

A Romanian circle dance and beach festival experiment for GTA VI Story Mode. Built to create a funny cinematic answer to “Why are you still in Chapter 3?” from actual gameplay.

[Project showcase and gameplay gallery](https://www.stefan-mni.ro/proiecte/hora-de-vice-city)

## Current version: v0.10.0 — Festival Studio

- Configurable circular formation of 4–50 dancers, with procedural Moldoveneasca and Petrecere choreography and 90–170 BPM tempo.
- NPC-only, player + NPCs, or player + a tracked copy of the other protagonist.
- Independent visual-only stage with a raised deck, performers, instruments and lights.
- Tracks its own spawned actors; emergency release for the borrowed protagonist. No radio manipulation or music bundled. No game files or saves distributed.

## Requirements and installation

Experimental **Story Mode only** mod, tested with VISE 1.2.2 / build 1.0.2.1. Requires an existing compatible VISE scripting runtime; this repository does not include the game, launcher, VISE binaries, or third-party game assets. Compatibility with other builds is unverified.

With the game closed, back up any existing matching files and copy these six files into the matching paths in your existing VISE runner:

```text
scripts/hora_ensemble.luau
scripts/hora_band.luau
scripts/lib/hora_core.luau
scripts/lib/hora_choreo.luau
scripts/lib/hora_rig.luau
scripts/lib/hora_stage_layout.luau
```

The original animation asset, hand probe and legacy experimental entry point are preserved for development history; they are not required for the current Festival Studio.

## Controls

1. Stand on foot on flat, open sand, away from story mission actors. Use a sufficiently large area for the selected group size.
2. **Ctrl+Shift+I** opens Festival Studio. Navigate with arrow keys, change options with left/right, Enter toggles the selected action, Backspace closes the menu. PageUp/PageDown on the dancer count changes it by five.
3. Choose count, dance style, tempo and participation mode; start/stop the circle from the menu. Stop the circle before changing its settings.
4. Toggle the visual stage independently from the studio, or use **Ctrl+Shift+B** as a backup.
5. **Ctrl+Shift+End** releases the actual player in an emergency. Stop the circle/stage before reloading scripts or changing saves. To uninstall, close the game and remove only the six installed files.

## Status and validation

This is an experimental mod, not an official Rockstar product. The dance and stage were filmed in actual Story Mode gameplay; exact hand contact, stable operation at the maximum 50 dancers, NPC speech suppression and performance on different hardware still require further validation. The stage is visual-only by design; use normal in-game headphones if desired.

Latest offline validation recorded: 18 lifecycle tests, 6 choreography tests and 7 stage-layout tests passed; Luau compilation and strict VISE validation passed. See the [development journal](DEVELOPMENT.md) for milestones and caveats.

## Development notes and references

- [Choreography research](docs/HORA-CHOREOGRAPHY.md)
- [Hand contact and rig research](docs/HORA-IK-RESEARCH.md)
- [Stage development](docs/HORA-STAGE.md)
- [VISE v1.2.2](https://github.com/letilav0/VISE/releases/tag/v1.2.2)

The project uses original procedural choreography inspired by Romanian folk dance. AI was used as development assistance, with code review, revisions, iterative in-game testing and creative direction by the project initiator. No copyrighted music or third-party game assets are bundled.