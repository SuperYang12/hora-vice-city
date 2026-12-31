# Development

2026-12-30 — v0.1.0 offline prototype
- The Windows runner was offline; prepared an isolated package in the cloud. No install or game execution.
- Mathematically spaced circle (8 NPCs, default radius 2.25 m, center 6.5 m ahead), per-slot ground preflight, exact tracked request ownership, one pending spawn at once, actor lifecycle cleanup, bounded timeout, leave-scene cleanup.
- Experimental original additive 4-second eight-count animation, stock scenario fallback, no music and no game assets. Both start/stop paths are non-conflicting Ctrl+Shift hotkeys.
- 11 offline lifecycle/geometry tests passed; static native/ABI validator clean; custom clip dictionary validates. Visual motion calibration and actual live FPS remain pending, particularly whether the blend and local axes yield the intended hora.

# v0.2.0-procedural

Live capture 277 showed broken full-body bind pose and floating limbs, while 278 showed working stock Latin scenario. Keep original tracked spawn lifecycle; use short-lived additive FK pose batches on natural idle skeleton, no full-body clip. Radius reduced to 1.65 m; small synchronized orbital side step and inward headings. Pose/spacing require in-game calibration. No music, no changes to Cinematic Lyrics.


## v0.3.0 pair probe
Separate Ctrl+Shift+U static pair. Measure native wrist/shoulder positions and common reach, test hypothesized arm IK slots with documented 11-cell ABI and log actual gap/errors. Never silently play stock dance. In-game verification pending.

## v0.3.1 measured FK pair probe
Live v0.3.0 baseline gap 0.582 m; best late sample 0.445 m and two target errors 0.454/0.389 m. IK null-target and slot approach did not deliver contact. Replace with bounded measured coordinate descent of two upper-arm/forearm additive quaternions, retaining natural base pose. Cap rotations, clear owned overrides on stop, no guessed native IK calls. Live validation pending.

## v0.3.2 palm-contact probe
Live v0.3.1 best measured wrist gap 0.110 m; screenshot demonstrated arm reach but forearms overlapped, and holding a stale optimum produced drift. Target estimated palm centers instead of wrist bones, add cost for a crossing/high elbow, reduce pair center spacing from 1.10 to 1.00 m, freeze only owned diagnostic actors, resume small corrections on persistent drift. No changes to the main circle or other mods.

## v0.3.3 idle lock
Live v0.3.2 still suffered unrelated idle gestures, e.g. nose scratching. Verified ambient/gesture native signatures against ViceHook catalog (gesture takes a third int). Cancel already-active tasks once, disable ambient and gesture overlays plus automatic arm/head IK/lookat on the exact owned actors, preserve standstill task, periodically reassert flags without task resets. Live verification pending.

## v0.4.0 rig-aware ensemble
Replaces guessing absolute clip values with measured bone-local coordinate bases via PED::GET_PED_BONE_COORDS offsets, two-bone analytic solution, absolute local quaternion composition, shared palm targets, bounded measured contact corrections and conditional ring movement. Eight actor calibration timesliced; all remain still if contact gate fails. Separate Ctrl+Shift+I; no change to U/H/J. Lower-body step is provisional; live acceptance remains outstanding.

## v0.4.1 frame pacing
Live v0.4.0 showed eight dancers visibly connected and rotating in a 3.6 s OBS clip; common mean grip gaps 0.06–0.09 m, occasional drift. Clip had 108 encoded frames at 30 fps (80 retained by coarse duplicate filtering, not a direct FPS measure). Fixed 20 Hz accumulator discards remainder at 30 Hz; update transform/pose every game tick, cache 48 interpolated footstep keys per actor, preserve sole orientation, use monotonic rotation and a short leg blend. Avoid false pause from one transient sample; log effective updates/s. No audio or game material added.

## v0.4.2 budget-safe preparation
Live v0.4.1 achieved 0.043 m mean and 0.061 m max estimated palm separation, then VISE stopped its tick callback: 120,000-step execution budget exceeded during all-actor step key generation. Expiring 1800 ms pose overrides explained hands dropping. Replaced monolithic 768 limb solves with at most eight per callback; refresh linked arms every 200 ms during preparation and start rotation only after all keys exist. Cache cursors reset on stop. Live retest pending.

## v0.4.3 lateral footwork
Live v0.4.2 recording (3.6 s) shows persistent visible hand contact and orbital movement; 45 consecutive two-second samples were mostly 0.059–0.081 m mean / 0.118–0.143 m max estimated palm separation before late drift. Measured update cadence varied 14.7–29.9/s. No execution-budget error. Further work: alternate stance and swing with 56% stance, 0.10–0.16 m half-travel tied to orbit speed and 0.11 m foot lift. Extend standstill task duration to 10 minutes to reduce potential expiration during extended takes. Keep original contact solution, bounded cache and hold pose. Visual footwork and long-duration stability require live verification.

## v0.4.4 stabilization
User reported tremor in v0.4.3, where continuous rotation typically reported 16–25 updates/s. Reuse bone maps and quaternion storage in the steady-state hot path, avoid redundant interpolation after startup, and smooth delta variation with bounded monotonic catch-up. Suppress standstill/dance conflicts: owned actors only, keep task, disable ragdoll and collision during choreography, restore collision on stop; test leg IK mode zero and preserve-task coordinate flag as live hypotheses (same-build ABI corroborated in ViceHook native catalog, meanings still require visual testing). Log worst frame delta with grip/cadence. No changes to player, ambient NPCs or other mods.

## v0.4.5 contact lock
Live v0.4.4 cadence initially improved to ~27–28/s, but mean estimated palm gap rose to 0.10–0.29 m, max 0.19–0.64 m; user saw hands wandering. Revert experimental collision, leg IK, ragdoll and keep-task/coordinate flags to previously stable setup; retain reusable pose buffers and shared clock. Tighten static contact gate to <0.095 m mean / <0.17 m max. During rotation, one neighbor pair is measured per 100 ms slice in the previous ring reference frame, bounded correction is eased into the arm solution, and outliers are ignored. Log correction count, validate on the same beach.

## v0.5.0 shared pivot experiment
Live v0.4.5 initially reduced palm gaps to ~0.058–0.104 m mean but drifted sharply to >1 m; user still saw heavy tremor. Rebase on sustained-contact v0.4.2. Replace eight independent per-frame root teleports with one invisible tracked parent prop, one heading update, and eight skeletal poses. Validate every attachment against original actor root position and heading, try radians first and degrees only if first attachment is otherwise verified, check group grip again, and abort/clean up if validation fails. ABI sources: VISE v1.2.2 cookbook tracked-object API and ViceHook native catalog ATTACH_ENTITY_TO_ENTITY, DETACH_ENTITY and IS_ENTITY_ATTACHED_TO_ENTITY. Exact engine flag and rotational behavior remain experimental; no claim of live acceptance.

## v0.5.1 tracked pivot model
Live v0.5.0 measured 0.022 m mean / 0.036 m maximum estimated palm separation, but the sample object request did not complete and the safety gate cleaned up the dancers. Switch to a ninth exact tracked ped using one of the known successful cast models, with no visibility or active AI, freeze/collision off, and the same attachment geometry validation. Log request status and elapsed time.

## v0.5.2 attached actor gesture lock
Live v0.5.1 verified all 8 attachments (root errors 0.095–0.099 m, heading error 0.000 rad) and sustained single-pivot rotation; user liked movement but observed scratching/hand gestures. The original suppression preceded attachment creation and may be reset by it. Reassert ambient/arm/head/event restrictions after each successful attachment, clear secondary tasks explicitly without clearing primary attachment tasks, and sweep one actor per tick. Track gesture query counts, hold LOD distance 100 m and extend standstill timer. ABI reference: ViceHook same-build catalog CLEAR_PED_SECONDARY_TASK and IS_PED_GESTURING, plus installed VISE hash-name list. Need in-game check; late large bone-read drift remains separate.

## v0.5.3 lively hora
Live v0.5.2 user accepted movement and asked for faster, more spirited dance. 32 rotating samples recorded zero gesturing queries, cadence mainly 20–28/s, hand gaps around 0.06–0.19 m mean. Preserve shared pivot and secondary-gesture lock. Increase orbit speed from 0.205 to 0.38 rad/s, shorten two-step cycle from 1.6 to 1.04 s (~115 steps/min), introduce 55% support stance, longer speed-matched lateral swing with 12 cm foot lift and 2.5 cm inward accent. Keep constant contact arm pose and a subtle monotonic rhythmic orbit. Live validation pending.

## v0.6.0 Hora Studio
User approved gesture lock and requested authentic movement plus a menu. Research sources and limits in docs/HORA-CHOREOGRAPHY.md. Added original four-measure Moldovan-inspired phrase with right/close/right, inward/back foot accents, left/close/left and measured shoulder-height grip; retained upbeat previous style. Ctrl+Shift+I HUD menu controls start/stop, 4–12 dancers, style and tempo; spacing uses constant chord and new minimum radius. Shared pivot and gesture sweep unchanged; live validation pending.

Validation: Luau 0.751 official CLI 11/11 lifecycle tests, 5/5 choreography tests (count, phrase reversal and hold, radial accents, finite bounded periodic feet, monotonic party orbit), compile success, geometry library analyzer clean, Python 5/5 grip geometry tests, strict VISE validator 0 errors/warnings. Actual game validation pending.

## v0.6.1 post-attachment calibration
Live v0.6.0 menu successfully spawned 12 dancers. All 12 shared-pivot attachments passed geometry verification (0.126–0.135 m root difference, zero heading error), but contact sample after attaching was 0.158 m mean / 0.612 m max, causing the old fatal gate to remove all actors. Require multiple samples rather than one, recapture the attached arm bases incrementally and re-solve lower grip targets if contact is not accepted, then apply bounded corrections. If calibration still fails, keep the visible formation standing and open the menu instead of deleting it.

## v0.6.2 longer continuous figures
Live v0.6.1 18.03 second footage showed 12 dancers maintaining a rotating circle but short forward/reverse phrases. User requested longer movement before changes. Double the Moldovan phrase to 16 beats without reducing the chosen tempo; repeat rightward travel, inward/back, and leftward return. Replace per-step stop/start interpolation with continuous Hermite speed across same-direction steps, zero at genuine stops/reversals. Retain pivot and gesture lock; reuse bone pose maps and leg quaternions to reduce allocations in 12-dancer scenes.

## v0.6.3 balanced direction
User requested longer leftward travel after v0.6.2. Extend leftward segment from 4 to 8 beats, matching rightward duration; left tangential distance is 2.02 m versus 2.10 m rightward, retaining gradual net progression instead of a short recoil. 20-beat phrase, 144 sampled keys, bounded 12-key preparation slices. Preserve hand and pivot behavior.

## v0.6.4 measured pivot offset compensation
Live v0.6.3: 12 rig captures and initial grip succeeded; attachment 1 was confirmed true with correct heading but root distance 0.265 m, exceeding old 0.20 m validation gate. The parent skeleton origin can differ from its entity position. Measure the three-component error and retry up to twice with bounded corrected attachment offsets; propagate the first validated correction as the next actor seed while keeping individual verification. If a valid attachment cannot be recovered, detach only owned actors, restore their original ring transforms, preserve standing pose, remove the invisible pivot and display the menu. No silent group deletion.

## v0.7.0 protagonist participation (opt-in)
User approved the v0.6.4 dance and requested Jason/Lucia, preferring the real controlled protagonist. Verified model keys from VISE v1.2.2 object_ped_catalog.hpp: Jason 0xB7431D4F0C0A634F, Lucia 0xA6B910D64A400959. Added menu mode NPCs / real player + NPCs / real player + tracked NPC copy of the other protagonist. The first slot coincides with the starting player location; borrowed actor is explicitly excluded from ownership/deletion even during early failure, pending drain and unload. Only temporary freeze/attachment/specific pose overrides on real player; no mission ownership, player swaps, save operations, secondary-task or AI flag mutations, or global input locks. Release detaches only from our pivot, clears the 12 bone overrides and unfreezes. Free-roam/on-foot only; live player participation remains experimental.

## v0.7.1 other protagonist selection
User confirmed opt-in real-player + NPC mode works and release log confirmed real player retained/unfrozen. Model comparison rejected the active protagonist because gameplay model/outfit key differs from the catalog spawn model. Read story identity via `PLAYER::_GET_PLAYER_CHARACTER_HASH` (`i32->u32`, slot 0) as documented in the official VISE v1.2.2 `scripts/examples/protagonist_switcher.luau`. Jason persChar 0x072B3FF4 -> spawn Lucia copy; Lucia persChar 0xD058819F -> spawn Jason copy. No protagonist switching, no story actor lookup/relocation, no save changes. Keep model comparison only as fallback.

## v0.7.2 live PersChar model resolution
v0.7.1 identified the active Lucia correctly (3495461279 / 0xD058819F) and selected Jason, but tracked spawn state failed for the player_jason name hash. Official VISE v1.2.2 `docs/re-deep/player-swap-and-mods-1.0.2.1.md` documents `PERSCHAR::_GET_PERSCHAR_MODEL_NAME(u32->u64)` as the read-only config lookup returning the true CModelInfo model, distinct from the protagonist identifier. Use the returned model for the tracked copy; log chosen hash and spawn status, show a menu error if refused. Never touch the actual partner actor.

## v0.8.0 Festival mode
User requested 50 dancers. Verified v0.7.2 resolved Jason model 0xFBF1DAE41545B75D and guest tracked spawn state 2; player released normally. Extend one circle to 50 at constant adjacent chord 1.133 m (~9.02 m radius), menu defaults to 50 for first festival test; 4–50 selectable, page keys ±5. VISE v1.2.2 pose source supports 4096 overrides; crowd uses up to 600 bones. Stage large actor activation, arm solves, contact sampling and pose updates in slices, keep a longer temporary pose TTL, use lower crowd key density and single parent transform. Crowd mode is experimental and may take a minute to prepare or reduce game FPS; no forced changes to ambient population or game graphics.

## v0.9.0 Festival stage experiment
Catalog-backed stage props and three procedural band performers; separate hotkey and tracked ownership, bounded deck plan, flat-ground checks and graceful fallback. No game assets or music distributed. 7/7 layout checks, 18/18 lifecycle and 6/6 choreography tests pass, compile and strict validation clean. See docs/HORA-STAGE.md. Live visuals/animation/FPS not yet validated.


## v0.9.1 Unified Festival Studio
Added independent band export/status and seventh menu row. Stage remains separate; no changes to hora rig or choreography. Tested compilation and strict VISE lint; both passed. Existing scripts backed up and runtime hashes matched.


## v0.9.2 Raised deck
Live feedback confirms stage props and musicians but ground fallback and raised keyboard. Alternate modular deck trial using real catalog models, dimensions logged, self-standing keyboard and rotated monitors. Tests passed, hot install after manual stage stop with verified backups.


## v0.9.3 Terrain compensation
Open beach refused due to overly strict height spread, now search nearby sites, level deck and add bounded foundation supports. Strict lint and compilation passed. Installed exact file with rollback.


## v0.9.4 Stage radio routing
Measured raised deck confirmed in v0.9.3 log. Added native radio emitter transfer and independent state machine: verify successful station tune and active emitter before personal radio off, restore on stop/failure, one emitter to avoid doubling. 6/6 radio tests, 7/7 layout checks, clean type check and strict VISE lint. Separate stage hot reload requires stage stopped.


## v0.9.5 Stage audio controls
Expanded diagnostics and exact station checks; entity volume slider 0-100%; existing Custom Radio controls displayed rather than undocumented injection. Validation passed, prior scripts backed up, repo commit. Live audio not claimed.


## v0.9.6 Stage station selection and gain
Direct stage selection of already configured custom radio stations, off mode, 200% default/300% experimental entity gain. Independent headphone state and safe restoration retained. 8/8 tests, strict validation and compile/typecheck passed; hot install after stop with backups. No claim of audible gain beyond engine clamp.


## v0.10.0 Visual-only festival and silent NPCs
Removed stage radio experiment as requested; maintained raised platform and band appearance. Added per-owned-ped speech suppression with a live ambient-speech query; never applies to real player. Installed after both stop events; previous files backed up, removed radio module moved to disabled backup. 31 offline checks, compilation and strict VISE validation pass. Listening test pending.

