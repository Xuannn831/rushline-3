# RUSHLINE 03 — Godot project

Open rush/project.godot with Godot 4.8 stable (standard build). Use the Compatibility renderer. The 3D meshes for the cars and the island are generated on launch. All textures, audio and fonts for this edition are included. No add-ons or servers are needed.

To export, install the matching official export templates and create the win directory beside rush. The Windows Desktop preset creates Rushline.exe plus Rushline.pck. Keep both files together. Include the text licenses from rush/assets in the distribution.

From the folder containing rush/ and test/, the equivalent commands are

    godot --headless --path rush --import
    godot --headless --path rush --export-release "Windows Desktop" ../win/Rushline.exe

You can run the standalone input tests and the mixer test from this same directory.

    godot --headless --path rush -s ../test/physics.gd
    godot --headless --path rush -s ../test/drive.gd
    godot --headless --path rush -s ../test/soundcheck.gd

The flows.gd test drives menus and saves local test records. Run it in a clean, disposable profile, separate from player data. For example, in a Linux development shell use

    XDG_DATA_HOME="$(mktemp -d)" godot --headless --path rush -s ../test/flows.gd

A real game run uses the Godot user data directory named Rushline 3. Changing Chinese text may require rebuilding the subset of Noto Sans CJK in assets/ui.otf. The existing subset covers the strings in this edition.

## Build checks

Six cars completed three courses using simulated digital inputs. The menu tests cover six destinations and six car switches, the three modes of steering assistance, free-drive traps, reversing, three solo runs, three AI races, resume, resets, and local times. Mixer amplitude checks use captured audio samples. The same data pack was also launched with a matching Linux release runtime and tested with keyboard events. Windows package structure was checked separately. Windows hardware performance remains unmeasured.
