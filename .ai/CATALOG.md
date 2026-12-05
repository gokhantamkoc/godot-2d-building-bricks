# Godot 2D Brick Catalog

> **Core Systems (Already Pre-installed — Do Not Recreate):**
> - `SignalBus` (Autoload, `features/scripts/core/SignalBus.gd`): Global events (`game_started`, `game_paused`, `game_over`, `level_completed`, `restart_requested`, `score_changed`, plus player/RPG and juice hooks).
> - `SettingsManager` (Autoload, `features/scripts/core/SettingsManager.gd`): Audio bus volumes (Master, Music, SFX, optional Dialog), fullscreen, VSync, FPS cap, quality preset / 2D MSAA, persisted to `user://settings.cfg`.
> - `GameState` (Autoload, `features/scripts/core/GameState.gd`): Score, high score, current level, pause toggle (`ui_cancel`), and run restart.
> - `scenes/ui_core/`: Pre-built `MainMenu.tscn`, `PauseOverlay.tscn`, `SettingsPanel.tscn`, `GameOverOverlay.tscn`, `BasicHud.tscn` (script: `features/scripts/ui/BasicHud.gd`), and `LoadingScreen.tscn` (script: `features/scripts/ui/LoadingScreen.gd`).
> - `UiTheme.tres` (`scenes/ui_core/`, project theme via `gui/theme/custom`): One Theme for all UI 2D art (fonts, 9-slice button/panel/slider textures, icons) with variations `MenuPanel`, `TitleLabel`, `OverlayBackdrop`. See skill `gd-core-ui-theme`.
> - `SceneLoader` (Autoload, `features/scripts/core/SceneLoader.gd`): All scene changes; low-pressure loading screen (old scene freed first, threaded loading, progress, tips, FPS cap), optional preloading of extra resources. See skill `gd-core-scene-loader`.
> - `AudioManager` (Autoload, `features/scripts/core/AudioManager.gd`): Non-positional SFX (`sfx_requested`), runtime sound manipulation of any bus, `set_tension()`. See skill `gd-core-audio`.
> - `MusicManager` (Autoload, `features/scripts/core/MusicManager.gd`): Crossfading music across scenes, pitch/tempo, synchronized layers, interactive clips. See skill `gd-core-audio`.
> - `JuiceManager` (Autoload, `features/scripts/core/JuiceManager.gd`): Trauma screen shake on the current `Camera2D` and hitstop freeze frames, driven by `SignalBus.camera_shake_requested` / `hitstop_requested`. See skill `gd-core-juice`.
> - `default_bus_layout.tres`: Audio buses `Master`, `Music`, `SFX`, `Dialog`, `Ambience`, `Cave`, `Hall`, `Muffled`.

---

## Movement Bricks (`features/scripts/movement/`)
- **`gd-move-topdown`** (`TopDownMover.gd`): 4/8-directional or grid-snapped movement with dash for Maze Runners, top-down RPGs, and dungeon crawlers.
- *(Planned)* **`gd-move-side-scroller`** (`SideScrollerMover.gd`): Auto-run, variable jump, coyote time, and gravity for Endless Runners and platformers.

## World & Level Generation (`features/scripts/world/`)
- **`gd-world-maze-generator`** (`MazeGenerator.gd`): Procedural DFS grid maze generator onto a `TileMapLayer` with start and exit coordinates.
- *(Planned)* **`gd-world-chunk-spawner`** (`ChunkSpawner2D.gd`): Infinite horizontal platform, obstacle, and loot chunk recycler.

## Audio (`features/scripts/audio/`)
- **`gd-audio-sound-component`** (`SoundComponent.gd`): Positional, polyphonic sounds for any entity, driven by `state_changed` / `action_triggered` like animations; hearing range presets NEAR / LOCAL / FAR; realistic distance (inverse-distance loudness, air absorption) and echo in AcousticZones.
- **`gd-audio-acoustic-zone`** (`AcousticZone.gd`): Area2D that makes a region sound like a cave, hall, or muffled space.
- **`gd-audio-ambience-zone`** (`AmbienceZone.gd`): Area2D background loop + random positional spot sounds, crossfading between zones.
- **`gd-audio-music-zone`** (`MusicZone.gd`): Area2D that switches music while the player is inside.

## RPG & Progression (`features/scripts/rpg/`)
- *(Planned)* **`gd-rpg-progression`** (`ProgressionComponent.gd`): XP tracking, level-up curves, and stat scaling.
- *(Planned)* **`gd-rpg-skill-tree`** (`SkillTreeComponent.gd`): Resource-driven unlockable passives and abilities.

## UI (`features/scripts/ui/`)
- *(Planned)* **`gd-ui-rpg-hud`** (`RpgHudLayer.gd`): CanvasLayer binding `SignalBus` stats to health/XP bars and skill popups.

## Combat & Game Feel (`features/scripts/combat/` & `features/scripts/vfx/`)
- *(Planned)* **`gd-combat-health`** (`combat/HealthComponent.gd`): Hit points, invulnerability frames, knockback, and death triggers.
- **`gd-vfx-shatter`** (`vfx/ShatterComponent.gd`): Splits a sprite or TileMapLayer tile into 2..10 random UV-mapped polygon pieces that fly apart (no particles), for mining rocks/ore, breaking walls, cracking ice.
- **`gd-vfx-particles`** (`vfx/GenericParticles2D.gd`): GPUParticles2D with one-click presets (rain, snow, waterfall, leaves, tornado, fireflies, fire, neon, magic, trail, explosion, sparks, dust, smoke), quick knobs (area, size, tint, glow, density, wind), emission along any Line2D/Path2D/Polygon2D outline, self-freeing `burst()` copies, and `action_triggered` / `state_changed` wiring.
- *(Planned)* **`gd-vfx-squash-stretch`** (`vfx/SquashStretch.gd`): Squash-and-stretch scale punches on a sprite, triggered by `action_triggered` / `state_changed` (jump, land, hit). Screen shake and hitstop are in the core `JuiceManager`.
