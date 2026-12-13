---
name: gd-architect
description: Master orchestrator for scaffolding 2D Godot games from modular brick components. Always invoke this skill first when asked to build or prototype a game.
---

# Godot 2D Brick Architect

## 1. Context Optimization Rules (Strict)
1. **Never** scan `features/scripts/` directly.
2. Read `.ai/CATALOG.md` first to identify which bricks match the user's game genre and mechanics.
3. Read **only** the `SKILL.md` (in `.ai/skills/<brick-name>/`) and `.gd` files (in `features/scripts/<category>/`) for the specific bricks selected from `CATALOG.md`.
4. Do **not** recreate core systems (`SignalBus`, `SettingsManager`, `GameState`, `AudioManager`, `MusicManager`, `SceneLoader`, `JuiceManager`, `SaveManager`, `scenes/ui_core/`, `default_bus_layout.tres`). Assume they are already autoloaded and functional. Read `.ai/skills/gd-core-audio/SKILL.md` when the game needs music, SFX, or sound manipulation, and `.ai/skills/gd-core-juice/SKILL.md` when it needs screen shake or hitstop, and `.ai/skills/gd-core-save/SKILL.md` when it keeps progress, has checkpoints, or lets the player return to earlier levels.

## 2. Standard Player Scene Contract (`scenes/generated/Player.tscn`)
When generating a playable character, always build this exact Godot node hierarchy:
- `Player` (`CharacterBody2D`, group `player`) — attached script: `res://scenes/generated/Player.gd`
  - `AnimatedSprite2D` — **MUST remain empty** (`sprite_frames = null`). Never generate placeholder textures or `ColorRect` nodes.
  - `CollisionShape2D` — **MUST remain empty** (`shape = null`).
  - `Camera2D` — optional; include it when the world is larger than the screen (e.g., mazes, scrolling levels), with the `CameraFollow` script for smoothing, limits, rooms, or zoom (read `.ai/skills/gd-camera-follow/SKILL.md`).
  - `AudioListener2D` — made current in `Player.gd` so the world is heard from the player, not the camera centre.
  - `Components` (`Node`) — attach selected mechanic nodes (e.g., `SideScrollerMover`, `TopDownMover`, `SoundComponent`, `ProgressionComponent`) as children here.

### `Player.gd` Wiring Rules
- Connect `state_changed(new_state: StringName)` and `facing_changed(dir: Vector2)` from any child node under `$Components` to `$AnimatedSprite2D`.
- Always guard animation playback with:
  ```gdscript
  if anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation(new_state):
      anim_sprite.play(new_state)
  ```

## 3. World & UI Rules
- Use native Godot 4 nodes (`TileMapLayer`, `Node2D`, `Marker2D`, `Camera2D`, `Area2D`).
- Leave `TileSet` resources on `TileMapLayer` nodes empty (`tile_set = null`) and `CollisionShape2D` shapes empty (`shape = null`) so the developer can assign custom art and shapes in the editor.
- Scrolling backgrounds are a `ParallaxBackdrop` with `BackdropLayer` children in `Main.tscn` (read `.ai/skills/gd-world-parallax/SKILL.md`). Leave each layer's `Sprite2D.texture` empty and list it in `ACTIVE_FEATURES.md` with its depth and repeat size.
- Always instance `PauseOverlay.tscn`, `GameOverOverlay.tscn`, and `BasicHud.tscn` (from `res://scenes/ui_core/`) inside a `CanvasLayer` named `UILayer` in `Main.tscn`. When the game shows player health, mana/energy, or buffs/debuffs, instance `AdvancedHud.tscn` instead of `BasicHud.tscn` and lay out its bars (read `.ai/skills/gd-ui-advanced-hud/SKILL.md`).
- When the game should not start the moment the scene loads (runners, racers, kids and party games), also instance `CountdownOverlay.tscn` under `UILayer` (read `.ai/skills/gd-ui-countdown/SKILL.md`).
- UI styling goes through the project theme `scenes/ui_core/UiTheme.tres` (read `.ai/skills/gd-core-ui-theme/SKILL.md`); new UI scenes use its type variations and leave its texture and font slots empty. Buttons, toggles, dropdowns, sliders and frames in new UI scenes use the `Art*` controls (`.ai/skills/gd-ui-art-controls/SKILL.md`) and get a `UiFeel` node with the shared `UiFeelProfile.tres` (`.ai/skills/gd-ui-feel/SKILL.md`). Keep `gd-ui-art-controls` and `gd-ui-feel` (and their scripts) during cleanup: `ui_core` depends on them.
- Emit global events (`SignalBus.game_over`, `SignalBus.score_changed`, `SignalBus.level_completed`) rather than coupling gameplay scripts directly to UI scenes.
- Scene changes go through `SceneLoader.change_scene(path, extra_resources)` (loading screen with tips; read `.ai/skills/gd-core-scene-loader/SKILL.md`). Never call `get_tree().change_scene_to_file()`. Put game-specific loading tips in `scenes/ui_core/LoadingScreen.tscn` (`tips`) and list its empty `backgrounds` in `ACTIVE_FEATURES.md`.
- When the game saves: put a `Saveable` under `Player/Components` and on every object to remember, and attach the triggers the game needs (read `.ai/skills/gd-core-save/SKILL.md`). List the choices (triggers, `SaveConfig.tres`, `after_death`) in `ACTIVE_FEATURES.md`.
- Restarting is owned by `GameState`: emit `SignalBus.restart_requested` (resets score and level, then reloads the scene). Do not reset score in gameplay scripts.

## 4. Execution Steps
1. Read `.ai/CATALOG.md` and select required bricks.
2. Generate `scenes/generated/Player.tscn` and `scenes/generated/Player.gd` following Section 2.
3. Generate `scenes/generated/Main.tscn` and `scenes/generated/Main.gd` following Section 3.
4. Run the Post-Scaffold Cleanup (Section 5).
5. Write `ACTIVE_FEATURES.md` in the cloned project root (Section 6).
6. Output a brief confirmation pointing the developer to `ACTIVE_FEATURES.md` for their art and animation polish pass.

## 5. Post-Scaffold Cleanup (Prevent Export Bloat)
- **Safety Check (mandatory, run first):** Skip the whole cleanup if **either** is true:
  - `project.godot` still has `config/name="Godot 2D Building Bricks"`, or
  - the project root folder is named `godot-2d-building-bricks`.

  That is the master template and must never be pruned. If a clone still carries the template name, stop and ask the developer to rename the project (`config/name`) before cleaning up.
- In a cloned game project, delete the unused brick scripts (each `.gd` together with its `.gd.uid`) inside the mechanic folders of `features/scripts/` (`movement/`, `world/`, `audio/`, `rpg/`, `combat/`, `vfx/`, ...) that were **not** selected from `.ai/CATALOG.md`, then delete any mechanic folder left empty.
- **Keep scripts that kept scripts name.** Some bricks mention another brick's class and do not compile without it (`Pickup.gd` uses `HealthComponent`, `StatPoolComponent`, `StatusEffect`, `StatusEffectsComponent`, `SoundComponent`; `HudStatBar.gd` uses `HealthComponent`; `Hurtbox.gd` uses `Hitbox` and `HealthComponent`; `ProjectileShooter.gd` uses `Projectile`, `Hurtbox`, `HealthComponent` and `StatPoolComponent`; `StateMachine.gd` uses `State`, `StateResource` and `HealthComponent`, and both state scripts use `StateMachine`). Before deleting a script, search the kept ones for its `class_name`; afterwards load the project headless and check for parse errors.
- **Never delete** `features/scripts/core/`, `features/scripts/ui/BasicHud.gd`, `AdvancedHud.gd`, `HudStatBar.gd`, `HudStatusRow.gd`, `HudStatusEntry.gd`, `HudIconBar.gd`, `Countdown.gd`, `LoadingScreen.gd`, `SaveSlotPanel.gd`, `SaveSlotEntry.gd`, `UiArt.gd`, the `Art*.gd` controls, `UiFeel.gd` or `UiFeelProfile.gd`; they back the autoloads and `scenes/ui_core/`.
- Delete the `tests/` folder (test scenes and their sample assets are template-only; they would bloat the export).
- Delete unused skill folders inside `.ai/skills/` (keep `gd-architect`, every `gd-core-*` skill, and the active game's skills) and remove their entries from `.ai/CATALOG.md`, so the cloned repository contains zero dead code or unused mechanics.

## 6. Human Blueprint (`ACTIVE_FEATURES.md`)
- In a cloned game project, generate `ACTIVE_FEATURES.md` in the project root containing:
  1. **Active Bricks:** List of kept mechanics, their script paths (`features/scripts/...`), and which scene nodes they are attached to.
  2. **Art & Animation Checklist:** Markdown checkboxes (`- [ ]`) listing every empty `AnimatedSprite2D` (with exact expected animation names like `idle`, `walk`, `dash`), empty `CollisionShape2D` (with recommended dimensions), empty `TileMapLayer` awaiting assets, the `UiTheme.tres` slots the game's UI uses (font, button states, `MenuPanel` frame, slider grabber/track), and the empty `Art*` control slots in `scenes/ui_core/` that the developer may fill per node.
  3. **Audio Checklist:** Markdown checkboxes for every empty audio slot: `SoundComponent.sounds` keys per entity (with suggested sound and loop yes/no), `AmbienceZone` bed / spot sounds, `MusicZone` and `MusicManager.play()` tracks, `AudioManager.register_sfx()` names, and the `UiFeelProfile.tres` UI sounds (hover, press, toggle, slide).
  4. **Juice & VFX Signal Hooks:** List of active `SignalBus` signals emitted by the game for attaching particles, screen shake, and sound effects, including every `camera_shake_requested` / `hitstop_requested` call with its values (handled by `JuiceManager`) so the developer can tune them.
