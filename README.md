# VR Gun Range

A personal sandbox shooting range for SteamVR, built in Godot 4.8 with OpenXR and Godot XR Tools. Targeted at the Valve Index.

![Range screenshot](docs/screenshot.png)

## Running it

1. Install [Godot 4.8](https://godotengine.org/download) (standard build) and SteamVR.
2. In SteamVR settings, make sure SteamVR is the active OpenXR runtime.
3. Open this folder in Godot and press Play (F5) with the headset connected.

## Controls (Index)

| Action | Input |
| --- | --- |
| Pick up / hold | Grip (squeeze) |
| Fire | Trigger on the hand holding the gun |
| Drop magazine | A on the gun hand |
| Rack / release slide / cycle bolt | Grip the slide or charging handle with your free hand, pull back and let go (or B on the gun hand) |
| Pump a shotgun | Hold the handguard with your second hand, slide it back and forward (or B) |
| Load | Hold a magazine under the grip and let go |
| Move / turn | Left stick / right stick (swappable) |
| Teleport (if turned on) | Click and hold the move stick, aim, release |
| Talk to the fabricator | Hold B on an empty hand at the station |

## The range

The console on the right divider has three tabs:

- **Range:** drills (plate rack, pop-ups, shoot house), jump to the long range or shoot house, move the lane target from 5 to 100 m, make it slide side to side, reset cans and targets.
- **Settings:** snap or smooth turning, teleport, walking speed, left-handed sticks, seated height boost, vibration, and whether B may rack. Saved between sessions.
- **Debug:** frame rate, headset refresh, which AI and voice backends work, recent errors, and buttons that nudge the held gun's position in your hand (saved per kind of gun).

The scoreboard on the left divider shows shots, hits, points, group size and drill times. Bullets take time to arrive and drop with distance: iron and red-dot sights are zeroed at 25 m, scopes at 100 m. Long-range targets stand at 50, 100, 200 and 300 m.

![Console](docs/console.png)
![Scope](docs/scope.png)

In the shoot house, green targets are friendlies: each one you hit adds 5 seconds.

## Gun fabricator

Turn around: behind you is a fabricator station. Point a hand at the screen (a laser appears), tap the description box, type on the virtual keyboard (or tap an example), and press **FABRICATE**. The gun and two magazines appear on the blue pad; magazines only fit the gun they were printed with. Every gun is saved and can be reprinted from the list.

![Fabricator](docs/fabricator.png)

Three backends, tried in this order in **Auto** mode (pick one explicitly with the Backend menu):

| Backend | Needs | Cost |
| --- | --- | --- |
| Claude API | an API key from a [Claude Console](https://platform.claude.com) account in `ANTHROPIC_API_KEY` | about 2–6 cents per gun, billed to the Console account |
| Claude Code | [Claude Code](https://code.claude.com) installed and logged in (e.g. with a Pro/Max subscription) | counts against that plan's usage limits |
| Presets | nothing (offline keyword matching) | free |

Optional settings (key, model, CLI path, default mode, voice) go in `fabricator.cfg`; see [docs/fabricator.example.cfg](docs/fabricator.example.cfg).

### Voice

Press **TALK** on the screen (press again to stop), or hold **B** on an empty hand while standing at the station and let go when you're done. What you said appears in the description box and the gun prints straight away (set `auto_fabricate=false` to check the text first). Speech is recognised locally, never sent anywhere except as the gun description:

| Recogniser | Setup |
| --- | --- |
| [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (preferred, accurate) | `whisper-cli.exe` on PATH (or `[voice] whisper_path`) and a model such as [`ggml-base.en.bin`](https://huggingface.co/ggerganov/whisper.cpp/tree/main) in the user data folder's `whisper/` subfolder (or `[voice] whisper_model`) |
| Windows speech (fallback) | nothing; uses Windows' built-in dictation, less accurate |

The game records the system default microphone; make the Index's mic the default recording device in Windows (SteamVR can switch it automatically), or name it in `[voice] input_device`.

New guns can be pistols, SMGs, rifles, shotguns or sniper rifles, with semi/burst/auto fire, pump or bolt actions (press **B** after each shot), shotgun pellets, suppressors, scopes, red dots, drum or stick magazines, stocks, foregrips and colours. Long guns can be held with both hands.

## Windows build

GitHub Actions runs the tests on every push and builds `VRGunRange.exe`: open the latest run under the repository's **Actions** tab and download the `VRGunRange-windows` artifact. Start SteamVR, then run the exe (you can add it to Steam as a non-Steam game). To build locally, install Godot's export templates and use the "Windows" preset.

## Development

See [CLAUDE.md](CLAUDE.md) for commands (tests, screenshots) and architecture.

Third-party: Godot XR Tools (MIT) in `addons/godot-xr-tools/`, GUT (MIT) in `addons/gut/`. Sound effects are generated by `tools/make_sfx.py`.
