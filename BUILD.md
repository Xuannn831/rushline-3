# RUSHLINE 03 — Godot project

Open `rush/project.godot` with Godot 4.8 stable (standard build). Use the Compatibility (`gl_compatibility`) renderer. The 3D meshes for the player cars, AI racers, civilian traffic, VFX pools, and the island are generated procedurally on launch. All textures, synthesized WAV/MP3 audio, and subsetted fonts are included. No add-ons or external servers are needed.

## Major Systems (v3.5)

- **Physics & Audio (`rush/dynamics.gd`, `rush/motor.gd`, `scripts/gen_audio.py`)**: Vertical spring-damper suspension with crest hops and landing shock, trail-braking and countersteer drift physics with drift-exit boost, AT/MT transmission (`Q`/`E` shifting, rev-limiter fuel cut, perfect-shift torque bonus), velocity-scaled guardrail/car collisions with hitstop requests, surface & bridge expansion joint pulses, and a 21-channel dynamic-headroom procedural audio mixer (`rush/assets/*.wav`).
- **Career, Traffic & Skills (`rush/progression.gd`, `rush/traffic.gd`, `rush/skills.gd`, `rush/roads.gd`)**: Starter selection (`RAIJIN R` / `TITAN RS`), CR/REP/Level progression, 6-part 3-stage performance upgrades, 6 visual customizations + 3 tuning sliders, 8 milestones, isolated Sandbox unlock toggle, pooled bidirectional traffic (near-miss, slipstream drafting, wrong-way, collision separation), Skill Chain combo scoring (up to 6x at night), 3 Drift Zones, 2 Speed Zones, and 3-star Speed Traps.
- **Visuals & VFX (`rush/vehicle.gd`, `rush/vfx.gd`, `rush/island.gd`, `rush/*.gdshader`)**: 3 lighting modes (Day / Sunset / Night with starry sky, night ocean shimmer, emissive town/bridge lighting, headlight beam cones + SpotLight3D), visual car mods (spoilers, spoke rims, stance/camber, metallic/matte/chameleon finishes, underbody neon), and pooled MultiMesh VFX (tire smoke, skidmarks, exhaust nitro/backfire flames, collision/scrape sparks).
- **Camera & UI (`rush/game.gd`, `rush/hud.gd`, `scripts/rebuild_font.py`)**: 4 dynamic sense-of-speed cameras (`近距跟车` / `远距跟车` / `引擎盖` / `保险杠`) with dolly-zoom FOV, acceleration spring-lag, landing dip, directional impact punch, hitstop, 3-tab Garage with live 3D preview and stat deltas, Starter Pick screen, Skill Chain / Zone HUD, AT/MT shift light & Turbo gauge, and 13-option Settings.

## Rebuilding Procedural Assets

- **Procedural Audio**: Regenerate the 14 synthesized WAV effects in `rush/assets/` with:

      python3 scripts/gen_audio.py

- **Subsetted Chinese UI Font (`rush/assets/ui.otf`)**: Whenever Chinese UI strings in `rush/*.gd` change, rebuild the Noto Sans CJK SC subset and verify 100% glyph coverage with:

      python3 scripts/rebuild_font.py

## Exporting

To export, install the matching official export templates and create the `win` directory beside `rush`. The Windows Desktop preset creates `Rushline.exe` plus `Rushline.pck`. Keep both files together. Include the text licenses from `rush/assets` in the distribution.

From the folder containing `rush/` and `test/`, the equivalent commands are:

    godot --headless --path rush --import
    godot --headless --path rush --export-release "Windows Desktop" ../win/Rushline.exe

## Verification & Headless Tests

Run the standalone physics, driving, and mixer tests from the repo root:

    godot --headless --path rush -s ../test/physics.gd
    godot --headless --path rush -s ../test/drive.gd
    godot --headless --path rush -s ../test/soundcheck.gd

The `flows.gd` test drives menus, garage switches, settings, fast travel, speed traps, reversing, and all solo/grid races while saving local records. Run it in a clean, disposable profile:

    XDG_DATA_HOME="$(mktemp -d)" godot --headless --path rush -s ../test/flows.gd

Additional feature test suites (if present under `test/`, e.g., progression/upgrades/skills/traffic/night/VFX/manual-gear verification) should likewise be run with a disposable `XDG_DATA_HOME`.

A real game run uses the Godot user data directory named `Rushline 3` (`user://azure.ini`), storing backward-compatible `[player]`, `[times]`, `[traps]`, and `[career]` sections.
