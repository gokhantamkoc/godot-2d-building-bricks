# Godot 2D Brick Catalog

> **Core Systems (Already Pre-installed — Do Not Recreate):**
> - `SignalBus` (Autoload, `features/scripts/core/SignalBus.gd`): Global events (`game_started`, `game_paused`, `game_over`, `level_completed`, `restart_requested`, `score_changed`, plus player/RPG and juice hooks).
> - `SettingsManager` (Autoload, `features/scripts/core/SettingsManager.gd`): Audio bus volumes, fullscreen, VSync, FPS cap, quality preset / 2D MSAA, persisted to `user://settings.cfg`.
> - `GameState` (Autoload, `features/scripts/core/GameState.gd`): Score, high score, current level, pause toggle (`ui_cancel`), and run restart.
> - `scenes/ui_core/`: Pre-built `MainMenu.tscn`, `PauseOverlay.tscn`, `SettingsPanel.tscn`, `GameOverOverlay.tscn`, and `BasicHud.tscn` (script: `features/scripts/ui/BasicHud.gd`).
> - `default_bus_layout.tres`: Audio buses `Master`, `Music`, `SFX`.

---

## Movement Bricks (`features/scripts/movement/`)
- **`gd-move-topdown`** (`TopDownMover.gd`): 4/8-directional or grid-snapped movement with dash for Maze Runners, top-down RPGs, and dungeon crawlers.
- *(Planned)* **`gd-move-side-scroller`** (`SideScrollerMover.gd`): Auto-run, variable jump, coyote time, and gravity for Endless Runners and platformers.

## World & Level Generation (`features/scripts/world/`)
- **`gd-world-maze-generator`** (`MazeGenerator.gd`): Procedural DFS grid maze generator onto a `TileMapLayer` with start and exit coordinates.
- *(Planned)* **`gd-world-chunk-spawner`** (`ChunkSpawner2D.gd`): Infinite horizontal platform, obstacle, and loot chunk recycler.

## RPG & Progression (`features/scripts/rpg/`)
- *(Planned)* **`gd-rpg-progression`** (`ProgressionComponent.gd`): XP tracking, level-up curves, and stat scaling.
- *(Planned)* **`gd-rpg-skill-tree`** (`SkillTreeComponent.gd`): Resource-driven unlockable passives and abilities.

## UI (`features/scripts/ui/`)
- *(Planned)* **`gd-ui-rpg-hud`** (`RpgHudLayer.gd`): CanvasLayer binding `SignalBus` stats to health/XP bars and skill popups.

## Combat & Game Feel (`features/scripts/combat/` & `features/scripts/vfx/`)
- *(Planned)* **`gd-combat-health`** (`combat/HealthComponent.gd`): Hit points, invulnerability frames, knockback, and death triggers.
- *(Planned)* **`gd-juice-hooks`** (`vfx/JuiceController.gd`): Camera2D trauma shake, hitstop freeze frames, and squash-and-stretch triggers.
