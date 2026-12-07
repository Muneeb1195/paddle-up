# Paddle Up

A minimalist, 100% offline 2D arcade paddle and brick-breaking collection built with Godot 4.7.

## Game Modes

- **Pong** — Classic vs. CPU across Easy, Medium, and Hard difficulties with climbing rally speed (first to 11).
- **Twin Paddles** — Endless mirrored keep-up where your top and bottom paddles move in opposite directions while juggling up to 5 balls and hitting `+5` bonus targets (3 lives).
- **Ricochet** — One-shot bank-shot puzzle arcade; curve around blockers using angled triangle deflectors and walls to clear targets (`10 × (bounces + 1)` scoring, 3 lives).
- **Brick Breaker** — Classic paddle & descending brick rows with adaptive paddle-hit cadence and sublinear HP scaling.
- **Ball Breaker** — Endless multi-ball volley where every cleared level adds another ball to your shot.

## Features

- **Precision Trajectory Preview** — Real-time multi-bounce shape-cast guide with adaptive smoothing, micro-jitter deadzone, and finger lift-off drift protection.
- **Brick Shapes & Effects** — Square, triangle, and circle bricks with HP scaling, shatter shader effects, and danger-edge vignette warnings.
- **Ball Retrieval** — Retrieve stray balls back to the launcher in Ball Breaker.
- **Edge-to-Edge Responsive Layout** — Centered `1000×2100` playfield (`canvas_items` + `expand`) with a pixel-locked tiled background grid across all mobile and tablet aspect ratios.
- **5 Accent Color Themes** — Teal, Cyan, Emerald, Charcoal, and Crimson.
- **Local High Scores** — Top 5 saved scores per game mode.
- **Auto-Pause & Atomic Saves** — Automatically pauses and saves active Brick Breaker / Ball Breaker runs when backgrounding on mobile.

## Tech Stack

- Godot 4.7 (strictly typed GDScript, GL Compatibility renderer)
- `MultiMeshInstance2D` with a 2D `ArrayMesh` ball pool (up to 10,000 pooled instances)
- 2D physics interpolation (`common/physics_interpolation=true`)
- `ConfigFile` settings + atomic `user://` JSON saves
- Slim 2D-only custom Android export templates (`custom.py`) built via GitHub Actions CI

## Building

### Android

```bash
godot --headless --import
godot --headless --install-android-build-template
godot --headless --export-release "Android" builds/PaddleUp.apk
```

### Requirements

- Godot 4.7 stable
- Android SDK (API 34+)
- Java 17 (for Gradle)

## Project Structure

```text
Scripts/
  Core/                 - GameConfig, BrickField, Entity, ButtonTweenHelper
  Entities/             - Ball, BallsBb, Trajectory, Player, BbModPlayer, CPU, Table
  Levels/               - LevelPong, LevelTwinPaddles, LevelRicochet, LevelBb, LevelBbClassic, LevelBbModern
  UI/                   - MainMenuUI, Games, HighScore, SettingsMenu, PauseMenu, EndScreen, InGameUI HUDs
Globals/                - SaveManager, Background, Fade, Global, AudioManager
Scenes/                 - Level, Entity, Brick, Table, and UI scenes
Themes/                 - FontTheme and shared StyleBox/LabelSettings resources
Assets/                 - 4x AA sprites, SVG mode icons, audio, fonts, shaders
store/                  - Google Play Store listing text and store graphics
docs/                   - GitHub Pages site and privacy policy
```

## License

All rights reserved. SoftwareWorks.
