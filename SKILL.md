---
name: neon-dash-maintenance
description: Use when updating, testing, documenting, or preparing a release of the Neon Dash Godot game.
---

# Neon Dash maintenance

1. Read the relevant scene, script, and existing smoke checks under `game/` before making a change.
2. Keep gameplay behavior and control documentation aligned with the implementation.
3. Add focused regression coverage to `game/tests/game_smoke_test.gd` when changing gameplay behavior.
4. Run the headless smoke test with the Godot 4.7.2 console executable.
5. For releases, verify the `Windows Desktop` export and output path, keep `NeonDash.exe` at the repository root, check its Git LFS configuration, and validate the `Web` export and GitHub Pages site served from `docs/`.
6. Preserve the root MIT license for original game code and Kenney's separate CC0 attribution in `game/CREDITS.md` and `game/assets/License.txt`.
7. Report tests that were not run and avoid claiming platform validation that has not been performed.
