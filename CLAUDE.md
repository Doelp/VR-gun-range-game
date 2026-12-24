# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A personal sandbox gun range for SteamVR, played on a **Valve Index**. Current state: an indoor range scene with a lounge (couches, TV mirroring the desktop) behind the firing line (lane, plate rack, pop-ups, 300 m lane, shoot house, drills, scoreboard), a console with range/settings/debug tabs, a hand-made pistol, and a **gun fabricator** station where guns are generated from a text description (Claude API, Claude Code CLI, or offline presets). Update this file as the project grows.

## Stack (decided)

- **Engine:** Godot 4.8 (GDScript), Forward+ renderer.
- **VR:** Godot's built-in OpenXR, with SteamVR as the OpenXR runtime (the Index has no other runtime). Do not add the old OpenVR/SteamVR GDExtension.
- **Interaction:** [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools) 4.5.2, vendored in `addons/godot-xr-tools/` (pickables, hand poses, locomotion, snap zones). Its autoloads (`XRToolsUserSettings`, `XRToolsRumbleManager`) are registered in `project.godot`.
- **Tests:** [GUT](https://github.com/bitwes/Gut) 9.7.1, vendored in `addons/gut/`; tests in `tests/`, config in `.gutconfig.json`.
- Don't edit vendored addons; upgrade them by replacing the folder from a release tag.

## Commands

Assume a Godot 4.8 binary as `godot` (in the cloud container it is not preinstalled: download `Godot_v4.8-stable_linux.x86_64.zip` from the godotengine/godot GitHub releases). Run `--import` once on a fresh checkout before anything else.

```bash
godot --headless --import                                                    # build .godot/ import cache
godot --headless -s addons/gut/gut_cmdln.gd -gexit                           # all tests (.gutconfig.json)
godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_weapon_state.gd -gexit   # one file
godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_weapon_state.gd -gunit_test_name=test_fires_when_chambered -gexit  # one test
python3 tools/make_sfx.py                                                    # regenerate placeholder WAVs in assets/audio/
# Desktop screenshot without a headset (needs Xvfb + mesa-vulkan-drivers in a headless box):
xvfb-run -a -s "-screen 0 1600x900x24" godot --xr-mode off --rendering-driver vulkan --resolution 1600x900 res://tools/screenshot.tscn -- out=$PWD/docs/screenshot.png
# ...views: fabricator, console, scope, lounge (add tv=on to mirror the X display; e.g. view=scope out=$PWD/docs/scope.png)
```

- VR itself can only be tested on the user's machine with SteamVR running; the cloud container has no headset. Keep game logic (ammo, chambering, scoring) in plain scripts GUT can exercise headlessly, separate from XR nodes.
- Throwaway scripts run with `godot <scene.tscn>` should start a failsafe `get_tree().create_timer(N).timeout -> quit()`: a script error in `_ready` otherwise leaves Godot running forever. `-s` scripts can't see autoloads, so anything loading XR Tools scenes must run as a scene, not via `-s`.
- Tests never call real AI backends (they use fakes and canned responses). A real end-to-end check costs a few cents: run a throwaway scene that creates a `Fabricator`, sets `mode = Fabricator.Mode.CLAUDE_CODE` (or API with a key) and awaits `fabricate("...")`.
- Commit the `*.uid` and `*.import` files Godot generates next to sources; `docs/` has a `.gdignore` so its images aren't imported.

## Valve Index specifics

- `openxr_action_map.tres` is the XR Tools demo map, which already has the Index profile. XR Tools and our scripts use its action names: `trigger_click` (fire), `grip` (pick up), `primary` (left stick move / right stick turn), `ax_button` (A: drop magazine), `by_button` (B: rack / slide release), `haptic`.
- The `StartXR` node (XR Tools) in `range.tscn` initialises OpenXR, sets `use_xr` on the viewport, and sets `Engine.physics_ticks_per_second` to the headset refresh rate. Held weapons jitter if physics runs slower than the display, so keep it.
- Controllers use the `aim` pose: a gun's origin is where the hand holds it, with the barrel along -Z. Grip/grab-point offsets have **not** been tuned in a headset yet.
- `PlayerBody` has `head_behavior_mode = Disabled`: with the default (Fade) the view went black at spawn, because resting on the floor set off XR Tools' head-collision check.

## Architecture

- `scenes/range/range.tscn` (main scene): StartXR, environment, the player rig, bench, targets, cans.
- `scenes/player/player.tscn`: `XROrigin3D` → camera, two `XRController3D`s, each with XR Tools low-poly hands + `FunctionPickup`; left stick moves, right stick turns; `PlayerBody`.
- `scenes/fabricator/fabricator.tscn` sits behind the player (turn around): a table, an `XRToolsViewport2DIn3D` screen showing `fabricator_ui.tscn`, the XR Tools virtual keyboard, and a print pad. Both hands have an XR Tools `FunctionPointer` (laser only shows when aimed at UI) to use the screen.
- Weapons are split in three layers:
  - `WeaponData` (`weapon_data.gd`): a `Resource` of tuning values; each gun has a `.tres` (e.g. `pistol/pistol_data.tres`).
  - `WeaponState` (`weapon_state.gd`): pure `RefCounted` mechanics (magazine count, chamber, slide lock, fire-rate cooldown, SEMI/BURST/AUTO via `press_trigger`/`release_trigger`/`tick`, manual bolt/pump actions). No nodes, so it is fully unit-tested.
  - `Weapon` (`weapon.gd`, extends `XRToolsPickable`, `@tool`): reads the holding controller's buttons, launches `Bullet`s from the `Muzzle` marker along -Z (not hitscan: tests must await physics frames before checking hits), applies impulse to rigid bodies, recoil, haptics and sound. Shotguns cast `pellets` rays inside `spread_degrees`. It expects child nodes named `Model`, `Model/Slide`, `Muzzle`, `MagWell`, plus optional audio/flash nodes (see the header comment).
- `Ballistics` (pure: gravity + quadratic drag, zero angle), `Bullet`, `Effects` (bullet holes in group `bullet_holes`, casings, smoke, one-shot sounds, the echo bus), `RackGesture` (pure) + `ManualAction` (free hand works the slide/handle; support hand pumps; it disables that hand's `FunctionPickup` while near the handle), `ScopeView` (SubViewport magnifier, renders only while held). Don't bind `SceneTreeTimer`s to nodes that may be freed; use the node's `create_tween()`.
- Magazines (`Magazine`, `magazine.gd`) are pickables in a group the gun's `MagWell` (`XRToolsSnapZone`) names in `snap_require`: `pistol_magazine` for the hand-made pistol, `mag_<spec id>` for fabricated guns, so magazines only fit their own gun. While a magazine is seated, `WeaponState` owns the round count, and it is written back to the `Magazine` on eject. A hand pulling the magazine out is detected by polling the snap zone.
- Scripts that extend XR Tools classes must be `@tool` (the base classes are, and XR Tools' editor code calls methods on them), and must guard runtime logic with `Engine.is_editor_hint()`.
- Targets: anything with a `hit(info: Dictionary)` method gets called by a bullet (`position`, `normal`, `direction`, `damage`, `weapon`) and returns the points scored. Nodes in group `shot_listeners` get `on_shot_fired` / `on_shot_impact`. `PopTarget` is the fall-over kind (plates, pop-ups, friendlies). `RangeTarget` scores rings from the hit position in its local XY plane (`score_for_offset` is static and tested).
- Physics layers (named in `project.godot`) follow XR Tools: 1 static world, 2 dynamic world (cans), 3 pickables, 17 held objects, 18 hands, 19 grab handles, 20 player body. Shots use `Weapon.hit_mask` (layers 1–3).
- Fabricator pipeline (`scenes/fabricator/`):
  - `GunSpec`: the gun as data. `json_schema()` is what the AI must return (every field required, no extras, as structured outputs need); `from_dict()` treats input as untrusted: it fills archetype defaults, falls back on unknown enum values, and clamps every number (`RANGES`). `to_weapon_data()` maps it onto `WeaponData`. Add a field in all four places (vars, schema, `from_dict`, `to_dict`).
  - `GunBuilder`: builds a `Weapon` + `Magazine`s in code from primitives, honouring the node-name contract above; `magazine_length()` must match `build_magazine()`.
  - Backends (`backends/`, all extend `FabricatorBackend` and return `ok(spec)` / `fail(msg)`):
    - `AnthropicApiBackend`: raw HTTPS to `/v1/messages` (no Godot SDK exists) with `claude-opus-5-5`, `output_config.format` json_schema, effort `medium`, and server-side refusal fallback (`fallbacks: "default"` + beta header `server-side-fallback-2026-07-01`). Key from `ANTHROPIC_API_KEY` or `user://fabricator.cfg`.
    - `ClaudeCodeBackend`: runs `claude -p <prompt> --output-format json --json-schema <schema> --tools= --no-session-persistence` on a thread and reads `structured_output`; it uses Claude Code's own login (e.g. a subscription). **`OS.execute` wraps arguments in double quotes without escaping inner quotes**, so every argument with quotes goes through `escape_quotes()`, and descriptions are stripped of shell metacharacters. Pass `--tools=`, not an empty string argument.
    - `PresetBackend`: offline keyword matcher; always available, so AUTO mode never fails outright.
  - `Fabricator`: AUTO tries API → Claude Code → presets, skipping unavailable ones and falling through failures (the status line lists what was skipped). Saves every spec as JSON in `user://guns/` and reprints from there; a new print removes earlier prints nobody picked up. Config: `docs/fabricator.example.cfg`.
  - Voice (`voice/`): `VoiceInput` (child of `Fabricator`) records via `VoiceRecorder` (muted `VoiceRecord` bus + `AudioEffectRecord`; mic open only while recording; needs `audio/driver/enable_input`), converts with `WavUtil` to 16 kHz mono 16-bit WAV in `user://voice/`, then tries `Transcriber`s in order: `WhisperCppTranscriber` (`whisper-cli -nt -np --prompt <gun vocabulary>`), `WindowsSpeechTranscriber` (Windows PowerShell 5.1 + System.Speech, script passed with `-EncodedCommand` so no quoting issues). Text goes to the description and, with `auto_fabricate`, straight to `fabricate()`. Push-to-talk: B on a controller holding nothing, within `push_to_talk_range` of the station. `process_samples()` is the mic-free entry point tests use. `ProcessRunner` is the shared threaded `OS.execute` / PATH lookup.
- Range (`scenes/range/`): `RangeDirector` builds the extra areas in code, moves the lane target, runs drills and the scoreboard; rules live in the pure `Drill` and `RangeStats`.
- `scenes/range/firing_line.gd`: five booths and the player barrier (physics layer 4: the player body and teleport collide with it, shots and thrown things don't), so players can't go downrange (the shoot house stays walkable and is fenced off). Guns and magazines left downrange return to a bench.
- `scenes/range/facility.gd`: the building (walls, ceiling, lamps) in code. There is no sun; new areas need their own lamps.
- Scenery: `scenes/decor/decor.gd` has the helpers (triplanar textured materials, boxes, models, signs); `RangeDecor` and `Lounge` use it. Textures and models are CC0 from Poly Haven in `assets/polyhaven/` (list new ones in its `CREDITS.md`; set their `.import` to VRAM compression, `compress/mode=2`). Triplanar materials are world-space, so only for static things. Keep the lounge doorways (x = ±3 at z = 4) clear; a test checks.
- `scenes/lounge/`: `Lounge` builds the room. `Seat` and `Television` are hand-pointer targets (physics layer 21) that ignore a hand holding something. `PlayerRig.sit()` disables `PlayerBody` and places the XR origin; `stand_up()` places body and origin itself because a disabled body is stale, so `XRToolsPlayerBody.teleport` can't be used there. `DesktopStream` runs the user's FFmpeg (`ddagrab`, then `gdigrab`; `x11grab` on Linux) and reads raw RGB frames from `OS.execute_with_pipe` on a thread. No audio capture: desktop sound already plays on the same PC. `TvRemote` is voice control (its own `VoiceInput`, borrowing the fabricator's transcribers); `TvCommand` is the pure parser. YouTube opens in the desktop browser via `OS.shell_open`; `yt-dlp` (optional) supplies pick-by-number results; media keys are Windows-only.
- `scenes/games/`: the game room through the lounge's right wall (`GameRoom`, x 6..13). `Darts` (own flight integration in `Dart`, pure `DartRules`), `Hoops` (rigid-body balls, pure `HoopRules`), `Pinball` (its own 2D physics in the pure `PinballSim`, not the 3D engine; triggers of empty hands are flippers/plunger when the head is at the table), a decorative poker table. `ArcadeButton` is a hand-pointer target; `Scores` keeps bests in user://arcade.cfg.
- Guns are built from `GunParts` (extruded side profiles with bevels), for both `GunBuilder` and the hand-made pistol (`pistol_model.gd`); `HandPoses` sets the finger poses on grab points. Booth guns, magazines and RESTOCK buttons live in `FiringLine`.
- Drills (`Drill`): plates, pop-ups, shoot house, reaction (lit plate), moving targets, score attack (points x distance); the last two are higher-is-better.
- `DesktopMouse` makes the TV a touch screen (PowerShell helper on Windows, xdotool on Linux); tests use its `sink`.
- Sounds are all synthesised by `tools/make_sfx.py`.
- `scenes/settings/`: `GameSettings` (user://settings.cfg; add new settings to `SPEC`), `GripOffsets` (per gun kind), `Diagnostics` (use `Diagnostics.report` for problems the player should see). `PlayerRig` applies settings to `player.tscn`; the seated boost is a "stilt" collision shape under `PlayerBody` (moving the XR origin directly gets undone by XR Tools).
- `scenes/console/`: the in-world console UI, built in code, finds the game through groups (`range_director`, `fabricator`, `weapons`, `player_rig`).
- CI (`.github/workflows/ci.yml`) runs GUT and exports the Windows preset in `export_presets.cfg` (committed; no secrets in it).
- Planned: modelled parts to replace primitives; hand-pose tuning per gun.
- Keep everything in text formats (`.tscn`, `.tres`, `.gd`) so scenes stay diffable; `.godot/` is git-ignored.
