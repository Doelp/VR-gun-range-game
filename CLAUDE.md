# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A personal sandbox gun range for SteamVR, played on a **Valve Index**. Current state: one range scene, one pistol with detachable magazines, ring targets and knock-over cans. Update this file as the project grows.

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
```

- VR itself can only be tested on the user's machine with SteamVR running; the cloud container has no headset. Keep game logic (ammo, chambering, scoring) in plain scripts GUT can exercise headlessly, separate from XR nodes.
- Throwaway scripts run with `godot <scene.tscn>` should start a failsafe `get_tree().create_timer(N).timeout -> quit()`: a script error in `_ready` otherwise leaves Godot running forever. `-s` scripts can't see autoloads, so anything loading XR Tools scenes must run as a scene, not via `-s`.
- Commit the `*.uid` and `*.import` files Godot generates next to sources; `docs/` has a `.gdignore` so its images aren't imported.

## Valve Index specifics

- `openxr_action_map.tres` is the XR Tools demo map, which already has the Index profile. XR Tools and our scripts use its action names: `trigger_click` (fire), `grip` (pick up), `primary` (left stick move / right stick turn), `ax_button` (A: drop magazine), `by_button` (B: rack / slide release), `haptic`.
- The `StartXR` node (XR Tools) in `range.tscn` initialises OpenXR, sets `use_xr` on the viewport, and sets `Engine.physics_ticks_per_second` to the headset refresh rate. Held weapons jitter if physics runs slower than the display, so keep it.
- Controllers use the `aim` pose: a gun's origin is where the hand holds it, with the barrel along -Z. Grip/grab-point offsets have **not** been tuned in a headset yet.
- `PlayerBody` has `head_behavior_mode = Disabled`: with the default (Fade) the view went black at spawn, because resting on the floor set off XR Tools' head-collision check.

## Architecture

- `scenes/range/range.tscn` (main scene): StartXR, environment, the player rig, bench, targets, cans.
- `scenes/player/player.tscn`: `XROrigin3D` → camera, two `XRController3D`s, each with XR Tools low-poly hands + `FunctionPickup`; left stick moves, right stick turns; `PlayerBody`.
- Weapons are split in three layers:
  - `WeaponData` (`weapon_data.gd`): a `Resource` of tuning values; each gun has a `.tres` (e.g. `pistol/pistol_data.tres`).
  - `WeaponState` (`weapon_state.gd`): pure `RefCounted` mechanics (magazine count, chamber, slide lock, fire-rate cooldown). No nodes, so it is fully unit-tested.
  - `Weapon` (`weapon.gd`, extends `XRToolsPickable`, `@tool`): reads the holding controller's buttons, hitscans from the `Muzzle` marker along -Z, applies impulse to rigid bodies, recoil, haptics and sound. It expects child nodes named `Model`, `Model/Slide`, `Muzzle`, `MagWell`, plus optional audio/flash nodes (see the header comment).
- Magazines (`Magazine`, `magazine.gd`) are pickables in group `pistol_magazine`; the gun's `MagWell` is an `XRToolsSnapZone` with `snap_require = "pistol_magazine"`. While a magazine is seated, `WeaponState` owns the round count, and it is written back to the `Magazine` on eject. A hand pulling the magazine out is detected by polling the snap zone.
- Scripts that extend XR Tools classes must be `@tool` (the base classes are, and XR Tools' editor code calls methods on them), and must guard runtime logic with `Engine.is_editor_hint()`.
- Targets: anything with a `hit(info: Dictionary)` method gets called by a shot (`position`, `normal`, `direction`, `damage`, `weapon`). `RangeTarget` scores rings from the hit position in its local XY plane (`score_for_offset` is static and tested).
- Physics layers (named in `project.godot`) follow XR Tools: 1 static world, 2 dynamic world (cans), 3 pickables, 17 held objects, 18 hands, 19 grab handles, 20 player body. Shots use `Weapon.hit_mask` (layers 1–3).
- Planned: more guns as new `WeaponData` + scenes reusing `Weapon`; world-space scoreboard UI; hand-pose tuning per gun.
- Keep everything in text formats (`.tscn`, `.tres`, `.gd`) so scenes stay diffable; `.godot/` is git-ignored.
