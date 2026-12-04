# Godot 2D Building Bricks — Agent Guide

This repository is **not a game**. It is a reusable template for building 2D games in Godot 4.6 with minimal effort. Games are made by cloning this template and assembling **bricks** (self-contained mechanic scripts) into generated scenes. The maze in `scenes/generated/` is only a sample showing how bricks are wired.

## Building a game from this template
When asked to build or prototype a game, read and follow `.ai/skills/gd-architect/SKILL.md` first. It defines the brick selection process, the Player/Main scene contracts, the post-scaffold cleanup, and the `ACTIVE_FEATURES.md` hand-off. The skills in `.ai/skills/` are not auto-discovered by any tool; open them by path.

## Folder structure (do not change it)
| Path | Contents |
|---|---|
| `.ai/CATALOG.md` | Index of every brick (available and planned), grouped by category. Start here. |
| `.ai/skills/<brick-name>/SKILL.md` | Setup instructions and emitted signals for one brick. `gd-architect` is the orchestrator. |
| `features/scripts/core/` | Autoloads: `SignalBus`, `GameState`, `SettingsManager`. Never recreate or delete. |
| `features/scripts/ui/` | Scripts for UI scenes that live in `scenes/ui_core/` (e.g. `BasicHud.gd`). |
| `features/scripts/<category>/` | Brick scripts by mechanic: `movement/`, `world/`, and planned `rpg/`, `combat/`, `vfx/`. |
| `scenes/ui_core/` | Ready-made `MainMenu`, `PauseOverlay`, `SettingsPanel`, `GameOverOverlay`, `BasicHud`. |
| `scenes/generated/` | Game-specific `Main` and `Player` scenes produced per game. |
| `default_bus_layout.tres` | Audio buses `Master`, `Music`, `SFX` (used by `SettingsManager`). |

## Core conventions
- **Bricks are decoupled.** Gameplay never references UI scenes directly; it emits `SignalBus` events (`score_changed`, `level_completed`, `player_died`, `sfx_requested`, ...) and the UI listens.
- **Bricks talk to the player through signals.** A brick under `Player/Components` emits `state_changed(StringName)`, `facing_changed(Vector2)`, `action_triggered(StringName)`; `Player.gd` maps states to `AnimatedSprite2D` animations of the same name.
- **Art slots stay empty.** `AnimatedSprite2D.sprite_frames`, `CollisionShape2D.shape`, and `TileMapLayer.tile_set` are left `null` for the developer's art pass. Never generate placeholder art or `ColorRect`s. Scripts must tolerate the empty slots.
- **Game flow is owned by `GameState`.** Score, high score, level, pause (`ui_cancel`), and restart. Restart = emit `SignalBus.restart_requested` (resets score/level, reloads scene).
- **UI layer.** `Main.tscn` instances `PauseOverlay`, `GameOverOverlay`, `BasicHud` under a `CanvasLayer` named `UILayer`.
- **Built-in nodes first.** Prefer Godot nodes (`TileMapLayer`, `Area2D`, `Camera2D`, `AnimationPlayer`, particles, `AudioStreamPlayer`) configured via `@export`s over doing everything in code. Runtime colour/effects via `ShaderMaterial` uniforms.
- GDScript style: static typing, `class_name` on bricks, `@export` / `@export_group` for tunables, `StringName` literals (`&"walk"`) for states and actions.

## Adding a new brick
1. Script: `features/scripts/<category>/<BrickName>.gd` (`class_name BrickName`, extends `Node`, finds its `CharacterBody2D` via parent or `Player/Components`).
2. Skill: `.ai/skills/gd-<category>-<name>/SKILL.md` with frontmatter (`name`, `description`), setup steps, exported settings per genre, and emitted signals.
3. Catalog: add or move the entry in `.ai/CATALOG.md` (drop the *(Planned)* tag).
4. New global events go into `features/scripts/core/SignalBus.gd`, never into ad-hoc autoloads.

## Working rules
- **No gold plating.** Build only what was asked. If an extra feature, helper, setting, or demo seems necessary, ask first.
- Stay inside this project folder; do not read other projects on the machine.
- **Never prune the template itself.** The cleanup in `gd-architect` only runs in a renamed clone (see its Safety Check).
- Keep docs in sync: when a script moves or its signals or exports change, update its `SKILL.md` and `.ai/CATALOG.md` in the same change.

## Verifying changes
Godot 4.6.1 (on this machine: `D:\Apps\Godot\Godot_v4.6.1-stable_win64_console.exe`). Load scenes headless and check the output for `ERROR`/`WARNING`:
```
<godot_console.exe> --headless --path . --editor --quit
<godot_console.exe> --headless --path . res://scenes/generated/Main.tscn --quit-after 120
<godot_console.exe> --headless --path . res://scenes/ui_core/MainMenu.tscn --quit-after 120
```
