# Neon Dash

A 2D endless runner with Kenney's CC0 platform art, tinted for a neon-night palette.

## Controls

- **Space** or **Up**: jump; press again in the air for a double jump.
- **Down**: slide under overhead beams.
- **Esc**: pause or resume.
- **Controller**: A / D-pad Up to jump, B / D-pad Down to slide, Start to pause; menu buttons support controller focus.

Collect gold and silver coins for bonus points. Silver coins are worth double, and collecting coins within 2.8 seconds builds a streak multiplier up to 4x. Flying bees can be slid under; other hazards require jumping or sliding. Pick up a shield to absorb one collision, a magnet to draw nearby coins toward you, or a rare heart to restore health. You have three hearts and brief invulnerability after a hit. Your best score is saved between runs.

## Run and build

Open `project.godot` in Godot 4.7.2 or run the exported `../NeonDash.exe`. The Windows export preset embeds the game data in the executable.

The Kenney New Platformer Pack is CC0; see [CREDITS.md](CREDITS.md) and `assets/License.txt`.

The headless gameplay checks can be run with:

```powershell
Set-Location .\game
& "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/game_smoke_test.gd
```

In an editor/debug run, press **F9** to start the fixed-seed, three-round visual bot test. It saves screenshots and a log under `../test_shots`. The bot is debug-only and disabled in exported release builds.

