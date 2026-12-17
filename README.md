# Neon Dash

A 2D endless runner set against a neon-tinted city skyline. Jump, double-jump, and slide through hazards, collect coins, and build a streak for a higher score.

## Gameplay

![Neon Dash gameplay screenshot](docs/screenshots/gameplay.png)

## Play

**[Play Neon Dash online](https://tahashiburrahman.github.io/neon-dash-runner/)**

The Windows x64 release is a standalone executable; no installer is required. Download `NeonDash.exe` from the repository's GitHub Release and run it.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Jump / double-jump | Space or Up | A or D-pad Up |
| Slide | Down | B or D-pad Down |
| Pause / resume | Esc | Start |

Collect gold and silver coins for bonus points. Silver coins are worth double; collecting coins within 2.8 seconds builds a streak multiplier up to 4x. Slide beneath flying bees and overhead beams, and jump or slide around other hazards. Shields absorb one collision, magnets attract nearby coins, and rare hearts restore health. Runs begin with three hearts, with brief invulnerability after a hit. Your best score is saved between runs.

## Build and test

- Godot **4.7.2** is used for development and exports.
- Open [`game/project.godot`](game/project.godot) in Godot to run or edit the game.
- Run the gameplay smoke test from the repository root:

  ```powershell
  Set-Location .\game
  & "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/game_smoke_test.gd
  ```

- Export with the **Windows Desktop** preset. It writes the release executable to `NeonDash.exe` in the repository root.
- The **Web** export is published from `docs/` on `main` by GitHub Pages.
- In an editor/debug run, press **F9** to start the fixed-seed, three-round visual bot test. Its screenshots and log are written to `test_shots/`; the bot is disabled in release builds.

`NeonDash.exe` is larger than GitHub's 100 MB regular-file limit. Git LFS is configured for it in [`.gitattributes`](.gitattributes); install Git LFS before adding and pushing the executable, or attach it to a GitHub Release instead.

## License and asset credits

The original Neon Dash source code is licensed under the [MIT License](LICENSE), including for commercial and freelance development use. The MIT license applies to the project's original code; it does not replace or change the terms for third-party assets.

Game art and sound are from Kenney's [New Platformer Pack](https://kenney.nl/assets/new-platformer-pack), released under CC0 1.0. The pack's license and attribution details are in [`game/CREDITS.md`](game/CREDITS.md) and [`game/assets/License.txt`](game/assets/License.txt).
