---
name: gd-move-lane
description: Lane movement (LaneMover) for lane runners and lane dodgers - one lane per left/right press with a smooth slide, lanes in any direction (straight or slanted), and a hop that lifts the sprite and lets ground hazards pass beneath. Invoke for endless/escape runners, lane racers, and lane-based dodge games.
---

# Lane Mover Brick

## Setup Instructions
1. Add a `Node` with `LaneMover` (`res://features/scripts/movement/LaneMover.gd`) under `Player/Components` (or directly under the body).
2. Place the body on the start lane in the scene. The other lanes are `lane_spacing` apart from it; the slide is added to the body's position, so a world scroller or another mover can move the body at the same time.
3. Forward motion is not part of the brick: scroll the world toward the player (spawned obstacles move themselves, e.g. from a `Spawner`, `gd-world-spawner`), or move the body with another component.
4. Jump: `jump_visual` is lifted (default: the first `Sprite2D` / `AnimatedSprite2D` of the body), the body stays on its lane. Put the body's `Hurtbox` (`gd-combat-hitbox`) into `airborne_disabled_areas` so hazards on the ground miss while airborne; pickups still collect.
5. Ensure the input actions exist: `move_left`, `move_right` (lanes), `move_up`, `action_primary` (jump). The template binds keyboard, gamepad D-pad, left stick and the A button to them.
6. Genre presets:
   - **Endless runner (side-by-side lanes):** `lane_count = 3`, `lane_spacing = (96, 0)`, `switch_time = 0.15`, `jump_time = 0.5`
   - **Three-quarter / slanted road:** `lane_spacing` along the road's cross direction, e.g. `(110, 0)` with a slanted road drawn behind
   - **Young players:** `switch_time = 0.2`, `jump_time = 0.7`, `jump_height = 64` (long, readable hops)
   - **Vertical lanes (top-down racer moving right):** `lane_spacing = (0, 64)`, `left_action = &"move_up"`, `right_action = &"move_down"`, `jump_actions = [&"action_primary"]`

## Exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| Lanes | `lane_count` | `3` | Number of lanes (1..9). |
| Lanes | `lane_spacing` | `(96, 0)` | Offset from one lane to the next, any direction. |
| Lanes | `start_lane` | `-1` | Start lane (0 = first, -1 = middle). The body's scene position is this lane. |
| Lanes | `switch_time` | `0.18` s | Slide time to the neighbour lane. A new press mid-slide re-targets at once. |
| Lanes | `ground_state` | `&"run"` | State reported on the ground. |
| Input | `input_enabled` | `true` | Off = no input (`set_lane` / `jump` still work). |
| Input | `left_action`, `right_action` | `move_left`, `move_right` | One lane per press. |
| Input | `jump_actions` | `[move_up, action_primary]` | Any of them jumps. |
| Jump | `enable_jump` | `true` | |
| Jump | `jump_height`, `jump_time` | `48` px, `0.55` s | Arc of the hop (sine curve). |
| Jump | `jump_direction` | `UP` | Lift direction of the visual. |
| Jump | `jump_visual` | auto | Node lifted while airborne. |
| Jump | `airborne_disabled_areas` | `[]` | Areas whose `monitorable` is off while airborne (the Hurtbox). |

## Code API
- `set_lane(lane, instant := false)`, `jump() -> bool`, `get_lane_offset(lane) -> Vector2` (where lane `lane` is, relative to the start lane; line spawned things up with it).
- Read: `current_lane` (lane it is on or sliding to), `is_airborne`.
- `save_state()` / `load_state(data)`: called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `state_changed(new_state)`: `ground_state` (`&"run"`), `&"jump"` (Player.gd plays the animations of the same name).
- `action_triggered(action)`: `&"lane_left"`, `&"lane_right"`, `&"lane_blocked"` (pressed at the edge), `&"jump"`, `&"land"` (SoundComponent / particles use the same names).
- `lane_changed(lane)`.

## Blueprint
`tests/integration/lane_runner/LaneRunnerTest.tscn` (template only): `LaneMover` + `Spawner` + `CountdownOverlay` + `HudIconBar` + Hitbox/Health on a three-lane road.
