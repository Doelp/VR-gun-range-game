# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A personal sandbox gun range for SteamVR, played on a **Valve Index**. Early stage: the repo held only a README when this file was written, so most of what follows is the chosen stack and the intended structure, not existing code. Update this file as the project takes shape.

## Stack (decided)

- **Engine:** Godot 4.x (GDScript), Forward+ renderer.
- **VR:** Godot's built-in OpenXR, with SteamVR as the OpenXR runtime (the Index has no other runtime). Do not add the old OpenVR/SteamVR GDExtension.
- **Interaction:** [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools) addon in `addons/godot-xr-tools/` (pickables, hand poses, locomotion, snap zones).
- **Tests:** [GUT](https://github.com/bitwes/Gut) in `addons/gut/`, tests in `tests/`.

## Commands

These assume the `godot` binary is on PATH (Godot 4, standard build). They apply once `project.godot` and the GUT addon exist.

```bash
godot --headless --import                                   # import assets / refresh .godot cache
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit        # all tests
godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_weapon.gd -gexit   # one file
godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_weapon.gd -gunit_test_name=test_fires_when_chambered -gexit  # one test
```

VR itself can only be tested on the user's machine with SteamVR running; the cloud container has no headset. Keep game logic (ammo, chambering, scoring, target state) in plain scripts that GUT can exercise headlessly, separate from XR nodes.

## Valve Index specifics

- OpenXR action map lives in `res://openxr_action_map.tres`; bind the `/interaction_profiles/valve/index_controller` profile explicitly (trigger value, grip force, A/B, thumbstick, trackpad, per-finger curl) rather than relying on generic fallbacks.
- Set `Engine.physics_ticks_per_second` to the headset refresh rate (Index: 80/90/120/144 Hz), read at runtime from `XRInterface` / `OpenXRInterface.display_refresh_rate`. Held weapons jitter if physics runs slower than the display.
- The main viewport needs `use_xr = true`, and the scene root needs `XROrigin3D` → `XRCamera3D` + two `XRController3D` nodes (`left_hand` / `right_hand` trackers).

## Intended architecture

- `scenes/player/` – XR rig (origin, camera, controllers, XR Tools hands, pickup functions, locomotion).
- `scenes/weapons/` – each gun is an `XRToolsPickable` subclass scene; shared firing logic (fire modes, magazine, chamber, slide/bolt state, recoil impulse, hitscan vs. projectile) in a common `Weapon` base script, with per-gun data in `Resource` files (`.tres`) so new guns are mostly data.
- `scenes/range/` – the range level: lanes, benches, target spawners, and UI (scoreboards as `SubViewport` panels in world space).
- `scenes/targets/` – targets react to hits through a single `hit(info)` method/signal so weapons don't know target types.
- Prefer text formats (`.tscn`, `.tres`, `.gd`) so scenes stay diffable; don't commit `.godot/` (import cache).
