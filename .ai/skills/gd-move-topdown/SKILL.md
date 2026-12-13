---
name: gd-move-topdown
description: Adds 4/8-directional or grid-snapped top-down movement to a CharacterBody2D. Invoke for Maze Runners, top-down RPGs, or dungeon crawlers.
---

# Top-Down Movement Brick

## Setup Instructions
1. Instantiate `TopDownMover` (`res://features/scripts/movement/TopDownMover.gd`) as a child of `Player/Components`.
2. Configure `@export` properties based on genre:
   - **Maze Runner (Smooth):** `four_way_only = true`, `snap_to_grid = false`
   - **Maze Runner (Retro Tile):** `four_way_only = true`, `snap_to_grid = true`, `grid_size = 32`
3. Ensure standard input actions exist (`move_up`, `move_down`, `move_left`, `move_right`, `action_primary` for dash). The template binds keyboard, gamepad D-pad, left stick and the A button (`action_primary`) to them.

## Emitted Signals (Auto-wired by `Player.gd`)
- `state_changed(new_state: StringName)` -> Emits: `&"idle"`, `&"walk"`, `&"dash"`
- `facing_changed(dir: Vector2)` -> Emits: `Vector2.UP`, `DOWN`, `LEFT`, `RIGHT`
- `action_triggered(action: StringName)` -> Emits: `&"dash_start"`, `&"dash_end"` (also when a `StateMachine` or death pauses the mover mid-dash)
