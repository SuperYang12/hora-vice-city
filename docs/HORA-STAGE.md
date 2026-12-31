# Festival stage v0.9.0 - experimental

Ctrl+Shift+B starts/stops a separate stage 25 m in front of the current on-foot protagonist. Use clear flat sand; stage artists face the starting point. Ctrl+Shift+I still controls the hora independently. For 50 dancers, start from the same position and heading for the two features, with at least 30 m of clear space ahead. No audio is included or fetched; the movements are original visual gestures at 140 BPM, not synced to a particular song.

## Design
- Verified VISE v1.2.2 `extra_catalog_data.hpp` model entries: platform, two stage speakers, two stage lights, microphone stand, folding table, piano keyboard and drum kit. No accordion or music-player scenarios confirmed. Three tracked band NPCs, with original measured skeletal arm poses, approximate drummer, pianist and singer gestures; experimental visual quality.
- The first tracked platform is measured with `GET_MODEL_DIMENSIONS` (64-bit model, two 16-byte output buffers); tile the measured AABB to at least 7.5 x 4 m with at most 30 parts. Reject oversized/tall/thin/unstreamable platforms and use an explicitly logged ground-band fallback. All other props are placed from measured bounds; keyboard sits on its support. Sample a 3x3 flat ground grid first. Props and actors owned only by this script; one pending spawn at a time; stop drains pending request. Never change story actor, save, ambient density, weather, radio or any other mod.
- Band is a separate `hora_band.luau` script plus `lib/hora_stage_layout.luau` (existing `hora_rig` library). Hot load only the new files, so the existing 0.8 circle can remain active. Stop band before replacing its script or changing save. Lighting: two constant soft point lights; no strobing.
- Model bounds, stage surface quality, musician foot placement, prop orientation, instrument hand contact and actual FPS need live testing. No claim of instrument playback or exact musical synchronization. If platform geometry is unsuitable we should author an original stage mesh rather than force arbitrary map assets.

## Technical sources
- [VISE v1.2.2 model source](https://github.com/letilav0/VISE/blob/v1.2.2/plugins/vise-menu/src/extra_catalog_data.hpp)
- [Stock scenario catalog](https://github.com/letilav0/VISE/blob/v1.2.2/plugins/vise-menu/src/scenario_catalog.hpp)
- [Tracked create API](https://github.com/letilav0/VISE/blob/v1.2.2/docs/luau-cookbook.md)
- [Native AABB reverse engineering](https://hexm.net/gta6-nativedb/misc/get_model_dimensions/); [point-light ABI](https://hexm.net/gta6-nativedb/graphics/draw_light_with_range/). Both match installed build native names/hashes.

## Validation
7/7 stage layout checks, 18/18 circle lifecycle tests, 6/6 choreography tests; Luau stage script compiles; pure layout passes static type check; strict VISE validator zero errors/warnings. Live validation is still required: start/stop once without hora, inspect platform and props, note any missing model, test musician hands on camera, then start with 8 dancers before 50. Check frame rate. On abnormal behavior toggle Ctrl+Shift+B to stop only this stage.

## v0.9.1 Unified Festival Studio
Ctrl+Shift+I opens the same menu for both independent modules; row 6 starts/stops the stage even when a circle is active. The stage script exposes latched status/toggle exports, uses its own tick for native calls, reports loading/live/cleanup, and retains Ctrl+Shift+B as optional backup. Previous files backed up before hot reload. Strict validation and compilation passed.


## v0.9.2 Raised deck
Live v0.9.1 confirmed three actors and all listed props; initial platform bounds rejected. Try seven measured stock rectangular deck models, prioritize flat plywood stacks, build at least 8 x 4.2 m and .68 m high in bounded layers (max 48 props), log exact chosen dimensions. Keyboard already includes stand; remove redundant table and face monitor speakers toward band. Live raised deck still needs verification. Layout tests, compile, type check and strict validator passed.


## v0.9.3 Terrain compensation
Live v0.9.2 rejected open beach due to .24 m relief limit. Search eight nearby locations, accept up to 1.25 m measured relief, keep deck horizontal and add up to 24 extra tracked downhill supports. Do not use ground fallback on a steep site. Compile and strict validator passed; actual placement and performance still need testing.


## v0.9.4 Stage radio routing
Live 0.9.3 built a plywood stage 8.78 x 4.97 m and .98 m high, three foundation supports, all three actors. Existing radio plugin has native game_sound and spatial_sound enabled. New stage radio module reads current player station hash, attempts owned stage monitors or radio/portable speaker, checks tuned station and active entity radio for two polls, then turns off personal radio. On stop or exhausted candidates, restore only if personal radio was disabled by this module. No source fetching, audio recording, copying or generation; uses existing in-game playback. Six mocked lifecycle checks, seven layout checks, static typing/compile and strict validation passed. Need live audible confirmation, especially custom stations, and confirmation that stopping restores headphones.


## v0.9.5 Speaker volume and player controls
V0.9.4 native tune and on calls were accepted on all props, but exact station verification failed. Check active station as well as tuned station and two on/audible flags; log changes to identify actual state. Stage emitter volume 0-100% (default 100), using script-owned entity radio volume override, not global device volume. Hora Studio has arrows for volume and shows existing configured Custom Radio 2.1.0 keys Home/End/Pause. Upstream plugin has no public direct song-control API; these native plugin shortcuts remain the supported route and depend on the plugin recognizing the selected station. No music imported/generated, no changes to Custom Radio files. Six radio tests, compilation and strict validator passed. In-game volume, verification, actual audibility and shortcuts require test.


## v0.9.6 Station selector and festival gain
User could not select headphone radio, so add menu row with Auto, existing custom stations YouTube 1/2/3 (verified local permanent IDs 2/3/4 and upstream VIP_RADIO_CUSTOM hash convention), and Off. Manual station choice requires no active headset. Only mute personal radio after confirmed exact station; restore on exit. Entity-volume request 0-300%, default 200% (engine may clamp; no guaranteed gain). No URLs, source retrieval, music assets or global volume changes. 8/8 mock state tests; compile/typecheck and strict lint pass. Native output and controller verification remain open.


## v0.10.0 Visual-only stage (current)
User preferred existing headphone radio. Removed experimental stage radio controls, emitter props, routing and boost entirely; previous variants remain in Git history and rollback files. Visual platform, terrain compensation, instruments, performers, unified menu and choreography retained. Disable ambient and scripted speech on tracked festival actors only with STOP_PED_SPEAKING, SET_IS_SCRIPTED_SPEECH_DISABLED and initial STOP_CURRENT_PLAYING_AMBIENT_SPEECH. No borrowed player or ambient NPC speech changes. 18/18 lifecycle, 6/6 choreography, 7/7 layout checks, compile and strict validation passed; listen in-game to verify. Prior radio restore returned false, so select headphone radio normally if needed, no active routing remains.

