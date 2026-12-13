---
name: gd-world-checkpoint
description: Area2D checkpoint (flag, bonfire, save crystal) that saves the game when the player touches it and is where the player comes back after dying or loading. Invoke for any game with respawn points or save points.
---

# Checkpoint Brick

Needs the pre-installed `SaveManager` (`gd-core-save`), and a `Saveable` on the player.

## Setup Instructions
1. Make one scene per kind of checkpoint, root `Area2D` with `Checkpoint` (`res://features/scripts/world/Checkpoint.gd`):
   ```
   Checkpoint (Area2D, Checkpoint.gd)
     AnimatedSprite2D     <- art slot stays empty; "idle" / "active" play if they exist
     CollisionShape2D     <- shape stays empty
     Saveable             <- keeps the flag up after a load
     SoundComponent       <- optional; sounds[&"activate"] stays empty
   ```
   The `Area2D` `collision_mask` must include the player's body layer (default layer 1 works).
2. The origin of the node is where the player's origin ends up. If that is not a good place to stand, add a `Marker2D` and set `respawn_point` to it.
3. The Game Over screen offers "Load Last Save" by itself (`after_death` on `GameOverOverlay`).

## Exports
| Variable | Default | Purpose |
|---|---|---|
| `player_group` | `&"player"` | Who activates it. |
| `respawn_point` | empty | Where the player stands after loading. Empty = this node. |
| `save_on_every_touch` | `true` | Touching the active checkpoint saves again (more coins, less health). Off = only becoming active saves. |

## Behaviour
- Only the last touched checkpoint of a level is active; the others go back to `idle`.
- The save holds everything as it is at the touch, including the player's health. A bonfire that heals does so in a listener of `activated`, which is emitted before saving.
- The player coming back inside it after a load does not count as a new touch.

## Code API
- `activate(body)` (e.g. from an interact button instead of touch; then leave the collision shape empty), `deactivate()`, `is_active`.

## Emitted Signals
- `activated(body)`: only when it becomes the active one, before the game is saved.
- `state_changed(state)`: `&"idle"`, `&"active"`.
- `action_triggered(action)`: `&"activate"`.
- **SignalBus:** `game_saved(slot)` through `SaveManager`.

## Blueprint
`tests/save/SaveTest.tscn` (template only): two checkpoints in level 1, one in level 2.
