# Development

2026-12-30 — v0.1.0 offline prototype
- The Windows runner was offline; prepared an isolated package in the cloud. No install or game execution.
- Mathematically spaced circle (8 NPCs, default radius 2.25 m, center 6.5 m ahead), per-slot ground preflight, exact tracked request ownership, one pending spawn at once, actor lifecycle cleanup, bounded timeout, leave-scene cleanup.
- Experimental original additive 4-second eight-count animation, stock scenario fallback, no music and no game assets. Both start/stop paths are non-conflicting Ctrl+Shift hotkeys.
- 11 offline lifecycle/geometry tests passed; static native/ABI validator clean; custom clip dictionary validates. Visual motion calibration and actual live FPS remain pending, particularly whether the blend and local axes yield the intended hora.
