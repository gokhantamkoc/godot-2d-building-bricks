---
name: gd-world-spawner
description: Timed spawning (Spawner) of weighted random scenes at Marker2D points, with interval range, alive / total limits and no-repeat points. Invoke for endless-runner obstacles and collectibles, enemy trickles in arenas and survivors-likes, falling objects, and ambient critters.
---

# Spawner Brick

## Setup Instructions
1. Add a `Node2D` with `Spawner` (`res://features/scripts/world/Spawner.gd`) to the level.
2. Add `Marker2D` children as spawn points (or list any `Node2D`s in `spawn_points`; with none, things spawn at the spawner).
3. Fill `scenes` (and optional `weights`, same order). The scenes stay the developer's (art slots empty as usual).
4. Spawned nodes go to `spawn_parent` (default: the spawner's parent, so they do not move with it). They move and free themselves (their own script, `VisibleOnScreenNotifier2D.screen_exited` -> `queue_free`, a `Pickup` despawn time...).
5. Set up each new node in `spawned(node, point)` (lane index from the point, speed, target). Ramp difficulty by lowering `interval_min` / `interval_max` from game code.
6. Genre presets:
   - **Endless runner obstacles:** one marker per lane at the far end, `interval_min = 1.2`, `interval_max = 2.0`, `avoid_same_point = true`
   - **Collectible trail:** a second spawner for coins, `interval_min = interval_max = 0.4`
   - **Arena enemy trickle:** markers around the arena edge, `max_alive = 8`
   - **Fixed wave:** `max_total = 20`, `first_delay = 2`

## Exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `scenes`, `weights` | `[]`, `[]` | Scenes and pick weights (missing weight = 1). |
| | `spawn_points` | `[]` | Points; empty = Marker2D children; none = the spawner. |
| | `spawn_parent` | spawner's parent | Where spawned nodes are added. |
| Timing | `autostart` | `true` | Start on ready (else `start()`). |
| Timing | `interval_min`, `interval_max` | `1.0`, `2.0` s | Random wait between spawns. |
| Timing | `first_delay` | `-1` | Wait before the first spawn (-1 = a normal interval). |
| Limits | `max_alive` | `0` | Skip ticks while this many are alive (0 = no limit). |
| Limits | `max_total` | `0` | Stop after this many (0 = endless). |
| Limits | `avoid_same_point` | `false` | No point twice in a row. |

## Behaviour
- Uses a child `Timer`, so pause and hitstop stop it. The countdown overlay (`gd-ui-countdown`) pauses the tree, so spawning waits for "GO".
- Spawned nodes are positioned at the point's `global_position`; `alive` drops them when they leave the tree.

## Code API
- `start()`, `stop()`, `is_running()`, `spawn_now(scene_index := -1, point := null) -> Node` (ignores limits), `get_points()`.
- Read: `spawn_count`, `alive`.
- `save_state()` / `load_state(data)`: called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `spawned(node, point)`.

## Planned
Wave lists (count, interval and scenes per wave, `wave_started` / `wave_cleared`) for tower defense and arena games.

## Blueprint
`tests/integration/lane_runner/LaneRunnerTest.tscn` (template only): two spawners (rocks, coins) with one marker per lane.
