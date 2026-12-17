# Contributor guidance

## Project layout

- The Godot project is in `game/`; open `game/project.godot`.
- Game scenes, scripts, tests, and source assets belong under `game/`.
- The Windows release executable is `NeonDash.exe` in the repository root.
- Keep generated Godot cache, local test output, and legacy workspace folders out of commits.

## Change workflow

- Preserve the current 1280x720, 60 FPS runner behavior and input bindings unless a task asks to change them.
- Follow existing GDScript patterns and Godot 4.7.2 project conventions.
- For gameplay changes, update the focused smoke checks in `game/tests/game_smoke_test.gd`.
- Run the smoke test from the repository root:

  ```powershell
  Set-Location .\game
  & "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/game_smoke_test.gd
  ```

- Export Windows Desktop using the `Windows Desktop` preset. The preset writes to `..\NeonDash.exe`.
- Export browser builds with the `Web` preset; publish the generated files from `docs/` on `main` using GitHub Pages.
- Original game code is licensed under the root `LICENSE` (MIT). Do not apply that license to third-party assets.
- Keep Kenney asset attribution and CC0 notices in `game/CREDITS.md` and `game/assets/License.txt`.
- Do not alter third-party asset terms.

## Release checks

- Verify the executable launches on Windows x64 and the gameplay smoke test passes.
- Verify the Web export succeeds and the GitHub Pages workflow deploys it.
- Keep the README controls, build instructions, screenshots, and changelog consistent with the shipped game.
- `NeonDash.exe` exceeds GitHub's regular 100 MB file limit; use Git LFS for it or attach it to a GitHub Release instead of committing it as a regular Git blob.
