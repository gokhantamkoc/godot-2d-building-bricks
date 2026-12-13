---
name: gd-camera-follow
description: Camera2D follow (CameraFollow) with smoothing, dead zone, velocity look-ahead, platformer vertical mode, smooth zoom and temporary focus, plus CameraRoom zones for per-room limits and zoom. Invoke for any game whose world is larger than the screen - platformers, Metroidvanias, dungeons, top-down RPGs, mazes, boss arenas.
---

# Camera Follow Brick

## Setup Instructions
1. Attach `CameraFollow` (`res://features/scripts/camera/CameraFollow.gd`) to the `Camera2D` under `Player`. It can also sit in `Main` (better when the player node is freed on death). It moves on its own either way.
2. Leave `target` empty: it follows its `CharacterBody2D` parent, else the first node in group `player`. A player that spawns later is picked up too.
3. Limits, pick one:
   - **One level:** set Camera2D's own **Limit** left / top / right / bottom.
   - **Rooms:** per room add an `Area2D` with `CameraRoom` (`res://features/scripts/camera/CameraRoom.gd`) and a `CollisionShape2D` child (shape left empty; the developer draws a `RectangleShape2D` over the room). Let neighbouring rooms touch, or the camera follows freely in the gap.
4. Call `snap()` after a respawn or teleport. Nothing is needed at scene start or on restart.
5. Genre presets:
   - **Platformer / Metroidvania:** `vertical_mode = PLATFORMER`, `dead_zone = (60, 0)`, `look_ahead = (120, 0)`, `jump_margin` a little above the jump height
   - **Top-down RPG / dungeon:** defaults, `CameraRoom` per room
   - **Maze / grid movement:** `look_ahead = (0, 0)`, `smoothing_speed = 8`
   - **Single-screen rooms:** `CameraRoom`s the size of the screen: the view stands still and glides from room to room
   - **Twin-stick / arena:** `dead_zone = (160, 100)`, `look_ahead = (0, 0)`

## Exports: CameraFollow
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `target` | empty | What to follow. Changing it at runtime glides over. |
| | `smoothing_speed` | `6.0` | Higher = tighter, `0` = locked to the target. |
| | `dead_zone` | `(0, 0)` px | Size of the box the target can move in without moving the camera. |
| | `transition_time` | `0.6` s | Glide to a new room, its zoom, or a new target. |
| Look Ahead | `look_ahead` | `(80, 50)` px | Lead in the direction of movement, `(0, 0)` = off. |
| Look Ahead | `look_ahead_full_speed` | `200` px/s | Target speed for the full lead. |
| Look Ahead | `look_ahead_smoothing` | `2.5` | How fast the lead builds up and recentres. |
| Vertical | `vertical_mode` | `FOLLOW` | `PLATFORMER` ignores jumps and settles on landing (needs a `CharacterBody2D`). |
| Vertical | `jump_margin` | `180` px | PLATFORMER: height above the last ground before the camera rises. |
| Vertical | `fall_margin` | `60` px | PLATFORMER: depth below the last ground before the camera follows down. |

The normal zoom is Camera2D's own `zoom` (same value for x and y).

## Exports: CameraRoom
| Variable | Default | Purpose |
|---|---|---|
| `zoom` | `0` | Zoom inside the room (2 = twice as close). `0` = the camera's own zoom. |
| `priority` (Area2D) | `0` | The higher one wins where rooms overlap (a boss arena inside a big cave). |

## Behaviour
- Runs after the movers in the physics tick, so it stops during pause and hitstop.
- Look-ahead is measured from actual movement, so it works with any mover. In PLATFORMER mode it is horizontal only, and `dead_zone.y` is not used.
- The target never gets further than 80 % of the way to the screen edge, however fast it falls or dashes.
- Rooms are found by the target's position, not by physics: collision layers do not matter. A room smaller than the view is centred.
- Camera2D's own position smoothing, drag margins and limit clamping are switched off at runtime; this script replaces them.
- `offset` is never touched: `JuiceManager` shake works as usual. It can also frame the player lower on the screen (e.g. `offset = (0, -80)`), but it shifts the view past the limits by the same amount.

## Code API
```gdscript
camera.focus_on(boss, 1.5, 1.2)   # look at a node for 1.5 s at zoom 1.2, then return
await camera.focus_finished
camera.zoom_to(1.6)               # wins over room zoom until reset_zoom()
```
- `snap()`: jump to the target and its room at once.
- `focus_on(node, hold := 0.0, focus_zoom := 0.0, blend_time := 0.6)`: `hold` counts after the glide arrives, `0` = until `release_focus()`. Use a `Marker2D` for a point. Ends by itself if the node is freed.
- `release_focus()`, `is_focusing()`.
- `zoom_to(value, time := 0.5)`, `reset_zoom(time := 0.5)`. Zoom order: focus, `zoom_to`, room, inspector.
- Read: `current_room`. On a `CameraRoom`: `get_limits() -> Rect2`, `contains(point)`.

## Emitted Signals
- `room_changed(room)`: the target entered another `CameraRoom` (`null` = none). Use it for room titles or enemy activation.
- `focus_finished`: a focus ended and the view starts gliding back.

## Blueprint
Template only:
- `tests/camera/CameraTest.tscn`: top-down, three rooms (scrolling, single-screen, zoomed-out arena), focus, zoom, teleport, shake.
- `tests/camera/CameraPlatformerTest.tscn`: side view, PLATFORMER mode, camera in the level with Camera2D limits.
