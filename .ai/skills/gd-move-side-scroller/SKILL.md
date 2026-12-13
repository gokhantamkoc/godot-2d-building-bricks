---
name: gd-move-side-scroller
description: Side-view movement (SideScrollerMover) for platformers and endless runners - run, gravity, variable jump tuned by height and time, coyote time, jump buffering, plus optional air jumps, dash, wall slide and wall jump, one-way platform drop, ladders, and auto-run with a speed ramp. Invoke for platformers, metroidvanias, and side-view runners.
---

# Side-Scroller Mover Brick

## Setup Instructions
1. Add a `Node` with `SideScrollerMover` (`res://features/scripts/movement/SideScrollerMover.gd`) under `Player/Components` (or directly under the `CharacterBody2D`).
2. Keep the body's `motion_mode` on **Grounded** (the default). Use only one mover per body: this one calls `move_and_slide()`, so `is_on_floor()` is valid for `CameraFollow`'s `PLATFORMER` mode.
3. Ensure the input actions exist: `move_left`, `move_right`, `move_up`, `move_down`, `action_primary` (jump), `action_secondary` (dash). The template binds WASD / arrows, gamepad D-pad and left stick, Space / A button, and Shift / X button to them.
4. Tune the jump to the level: `jump_height` in pixels (3 tiles of 32 px = 96), `time_to_peak`, `time_to_fall`. Gravity and jump speed are calculated from them; the project's gravity setting is not used.
5. **One-way platforms:** turn on One Way Collision on the platform's `CollisionShape2D` or on the tile's physics polygon. Jumping up through them is built into Godot; down + jump drops through.
6. **Ladders:** an `Area2D` with a `CollisionShape2D`, in the group `ladder`. No script. Its top edge must be level with the platform it leads to, and that platform must be one-way so the player can climb through it.
7. **Health:** with a `HealthComponent` (`gd-combat-health`) on the same body, set its `death_gravity` to `2100`. Death switches this mover off, so without it a body killed in the air hangs there. To match a tuned jump exactly, use `2 * jump_height / time_to_fall²`.
8. Genre presets (everything not listed stays at its default):
   - **Classic platformer:** defaults, `air_jumps = 1` for a double jump
   - **Precision platformer (Celeste-like):** `enable_dash = true`, `enable_wall_moves = true`, `time_to_peak = 0.32`, `time_to_fall = 0.26`
   - **Metroidvania:** start with `air_jumps = 0`, `enable_dash = false`, `enable_wall_moves = false` and switch them on from code as the player finds the abilities
   - **Endless runner:** `auto_run = true`, `run_speed = 260`, `auto_run_ramp = 4`, `auto_run_max_speed = 520`
   - **Young players:** `coyote_time = 0.18`, `jump_buffer_time = 0.2`, `time_to_peak = 0.5`, `time_to_fall = 0.45`, `jump_cut = 0`

## Exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| Run | `run_speed` | `240` px/s | Top speed; start speed in auto-run. |
| Run | `acceleration`, `friction` | `1800`, `2400` px/s² | Speeding up / stopping. |
| Run | `air_control` | `0.7` | Share of both that works in the air. |
| Jump | `jump_height` | `96` px | Height of a full jump (button held). |
| Jump | `time_to_peak`, `time_to_fall` | `0.38`, `0.3` s | Up time, and time to fall the same height. |
| Jump | `jump_cut` | `0.6` | Upward speed lost on early release. 0 = always full height. |
| Jump | `max_fall_speed` | `720` px/s | |
| Jump | `coyote_time` | `0.1` s | Jump still works this long after leaving a ledge or wall. |
| Jump | `jump_buffer_time` | `0.12` s | A jump pressed this early is done on landing. |
| Jump | `air_jumps` | `0` | Extra jumps in the air (1 = double jump). |
| Dash | `enable_dash` | `false` | |
| Dash | `dash_speed`, `dash_duration`, `dash_cooldown` | `600` px/s, `0.16` s, `0.5` s | Level burst; a jump cancels it, a wall ends it, and so does pausing the mover (`StateMachine`, death). |
| Dash | `air_dashes` | `1` | Dashes per airtime (0 = only on the ground). |
| Walls | `enable_wall_moves` | `false` | Wall slide (while pressing toward the wall) and wall jump. |
| Walls | `wall_slide_speed` | `80` px/s | |
| Walls | `wall_jump_push`, `wall_jump_lock` | `300` px/s, `0.15` s | Push away from the wall, and how long left / right is ignored after it. |
| One-Way Platforms & Ladders | `enable_drop_through` | `true` | Down + jump drops through one-way platforms. |
| One-Way Platforms & Ladders | `enable_ladders`, `climb_speed` | `true`, `140` px/s | Up / down climbs, left / right moves along it, jump jumps off, down + jump lets go. |
| One-Way Platforms & Ladders | `ladder_group`, `ladder_mask` | `&"ladder"`, all layers | Which `Area2D`s are ladders. |
| Auto-Run | `auto_run`, `auto_run_direction` | `false`, Right | Runs on its own; left / right input is ignored. |
| Auto-Run | `auto_run_ramp`, `auto_run_max_speed` | `4` px/s², `480` px/s | Speed gained per second, and its limit. 0 = constant speed. |
| Input | `input_enabled` | `true` | Off = no input (cutscenes); `jump()`, `dash()` and auto-run keep working. |
| Input | `left_action` ... `dash_action` | see step 3 | Input action names. |

## Code API
- `jump() -> bool`: ground, wall or air jump, whichever is possible; always full height.
- `dash(direction := 0) -> bool`: -1 left, 1 right, 0 = facing. Needs `enable_dash`.
- `auto_run_speed`: current auto-run speed; set it to `run_speed` to start the ramp again after a respawn. Good for a distance or speed display.
- Bounce pads: set the body's `velocity.y` to a negative value; the mover keeps it.

## Emitted Signals (Auto-wired by `Player.gd`)
- `state_changed(new_state)`: `&"idle"`, `&"run"`, `&"jump"` (rising), `&"fall"`, `&"dash"`, `&"wall_slide"`, `&"climb"`, `&"climb_idle"` (holding still on a ladder). Animations have the same names.
- `facing_changed(dir)`: `Vector2.LEFT`, `Vector2.RIGHT`. The body starts facing right.
- `action_triggered(action)`: `&"jump"`, `&"air_jump"`, `&"wall_jump"`, `&"land"`, `&"drop"`, `&"dash_start"`, `&"dash_end"` (SoundComponent / particles use the same names).

## Blueprint
`tests/movement/SideScrollerTest.tscn` (template only): every move in one level with on/off keys, one-way platforms, a ladder, a wall-jump shaft, a slope, `CameraFollow` in `PLATFORMER` mode, and an auto-run track.
