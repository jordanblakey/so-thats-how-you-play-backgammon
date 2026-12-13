# So That's How You Play Backgammon

A bright, minimalist 3D backgammon tutorial and AI campaign built in **Godot 4.3** (GL Compatibility), ported from the original TypeScript/Three.js web edition.

## Features

- **Interactive 4-Lesson Tutorial** — step-by-step guided lessons covering board movement, rolling doubles, hitting & blocked points, re-entering from the bar, and bearing off to win, complete with watercolor illustrations.
- **3-Match AI Campaign** — progress through **Novice**, **Intermediate**, and **Master** opponents with persistent save progress, active match resume, match history, and a Campaign Champion badge.
- **Full Classic Rules** — mandatory bar re-entry, maximal dice usage, higher-die enforcement, exact/overshoot bearing off, undo stack, and smart beginner-friendly move hints.
- **Minimalist 3D Board & Audio** — procedural beveled checkers, crisp pipped 3D dice with tumbling roll animations, pulsing move/hint indicators, SFX, and crossfading background music.

## Controls

| Action | Input |
| --- | --- |
| Select / move checker | Left-click |
| Roll dice | Click dice, click **Roll Dice**, or press `Space` / `R` |
| Hint | Click **Hint** or press `H` |
| Undo move | Click **Undo** or press `Z` |

## Running Locally

1. Open `project.godot` in **Godot 4.3+** (GL Compatibility renderer).
2. Let Godot import the assets in `assets/` on first launch.
3. Press **F5** to play.

## Smoke Test

```bash
godot --headless --path . --script res://tools/smoke_test.gd
```

## CI/CD & Distribution

Pushes to `main` run `.github/workflows/deploy-itch.yml`, which:
1. Imports the project and runs `res://tools/smoke_test.gd`.
2. Exports **Web (HTML5)** and **Windows Desktop (`.exe`)** release builds.
3. Pushes both channels to itch.io via `butler` using the `BUTLER_API_KEY` repository secret.

For manual local publishing, run `.\publish.ps1` (supports `-WebOnly`, `-WindowsOnly`, and `-DryRun`).

## Credits & Licenses

- Bundled fonts (`Varela Round`, `Space Mono`) are licensed under the SIL Open Font License (`assets/fonts/OFL.txt`).
