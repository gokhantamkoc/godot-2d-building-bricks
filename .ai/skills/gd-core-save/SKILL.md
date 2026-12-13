---
name: gd-core-save
description: Reference for the pre-installed SaveManager autoload and its attachable nodes - Saveable (what is saved), TimedAutosave and LevelAutosave (when), plus Continue, save slots, pause menu Save and Load Last Save. Read whenever a game keeps progress, has checkpoints or autosaves, or lets the player return to earlier levels.
---

# Save Manager (Pre-installed — Do Not Recreate)

A save holds the whole run: score, level and item tally (`GameState`), the player, and the state of every level visited. High score and settings have their own files and are not part of it. A game that attaches none of the nodes below never saves, and its menus look as if this did not exist.

## Setup Instructions
1. **What is saved:** add a `Node` with `Saveable` (`res://features/scripts/core/Saveable.gd`) under the `Components` node of every object that must be remembered, or directly under objects without one: player, enemies, pickups, checkpoints, doors, spawners, `MazeGenerator`. Decoration needs none. Objects without it start fresh on every load and visit.
2. **When it is saved:** attach what the game needs, in any combination.

| Attach | Where | Saves |
|---|---|---|
| `Checkpoint` (`gd-world-checkpoint`) | in the level | when the player touches it, and is where the player comes back |
| `TimedAutosave` (`core/TimedAutosave.gd`) | a `Node` under `Main` | every `interval_minutes` of play |
| `LevelAutosave` (`core/LevelAutosave.gd`) | a `Node` under `Main` | on `SignalBus.level_completed`, and again at the start of the next level |
| `show_save_button = true` | on the `PauseOverlay` instance | when the player presses Save Game |
| `SaveManager.save_game()` | any script | right then |

3. **Settings:** `features/scripts/core/SaveConfig.tres`.
4. **After dying:** `after_death` on the `GameOverOverlay` instance.
5. Levels must be scenes of their own, changed through `SceneLoader.change_scene()`. Levels swapped as children inside one `Main` scene are not supported.

## Settings
**`SaveConfig.tres`**

| Variable | Default | Purpose |
|---|---|---|
| `slot_count` | `1` | 1 = the main menu only gets Continue. More = also Load Game and the slot panel. |
| `file_format` | `BINARY` | `BINARY` small and fast, `ENCRYPTED` stops casual cheating, `JSON` readable (handy while developing). Old files stay loadable after a switch, except that `ENCRYPTED` refuses unencrypted ones. |
| `password` | empty | Required for `ENCRYPTED`. Changing it makes existing saves unreadable. It ships inside the game, so it does not stop determined cheaters. |

**`Saveable`**

| Variable | Default | Purpose |
|---|---|---|
| `save_position` | `true` | Position and rotation. Off for things an animation moves. |
| `save_components` | `true` | Everything on the object that has `save_state()`. |
| `remember_gone` | `true` | Collected or killed stays gone. Off = back after a load or a new visit. |
| `properties` | empty | More variables without code: `"is_open"`, or `"Lid:rotation"` for a child node. Plain data only, no nodes or resources. A setter that updates the visuals runs on load. |
| `player_group` | `&"player"` | Bodies in this group take their state along from level to level. |

**`TimedAutosave`:** `interval_minutes` (5), `wait_for_floor` (off; turn it on in side view, so nobody is saved falling into a pit), `player_group`. Pauses do not count and any other save restarts the wait.

**`GameOverOverlay.after_death`:** `LOAD_LAST_SAVE` (default), `BOTH`, `RESTART`. It only matters once this run was saved or loaded; before that there is just Retry.

## What the bricks save
| Brick | Saved |
|---|---|
| `HealthComponent`, `StatPoolComponent` | current and maximum value; a dead actor is gone |
| `StatusEffectsComponent` | effects with time left, stacks, hit count. An effect needs its own `.tres` file or a place in `starting_effects`. |
| `Pickup` | whether it was collected (one with `respawn_time` comes back) |
| `ProjectileShooter` | rounds in the magazine |
| `StateMachine` | the running state, which starts over. Not `data` or variables of `State` nodes: list those in `properties` (`"Components/StateMachine/Roar:is_done"`). |
| `Spawner` | spawn count, timer, and which spawned nodes are its own |
| `MazeGenerator` | size and seed, so the same maze is built again |
| `TopDownMover`, `LaneMover` | the grid cell or lane the body is heading for |
| `Checkpoint` | whether it is the active one |

**Your own script** takes part by having both methods (no registration):
```gdscript
func save_state() -> Dictionary:
	return {"fuel": fuel}            # text keys, plain data

func load_state(data: Dictionary) -> void:
	fuel = data.get("fuel", fuel)    # default for saves from before this variable existed
```
Optional: `is_gone() -> bool` (the object no longer exists although its node still does) and `get_save_position() -> Vector2` (global).

## Behaviour
- **Loading:** bricks get their state right after the level's `_ready` and before their own deferred start, so the HUD shows the right values at once. Positions follow after those deferred calls and win over what the level did at its start.
- **Same level:** loading a save made in the running level is instant, like a restart. Any other goes through the loading screen.
- **Level changes** remember the level being left, in memory until the next save. Coming back finds it as it was. The player keeps health, stats and buffs, but stands where the level puts it.
- **Spawned objects** (enemies, loot) are created again if the root of their scene has a `Saveable`. Signals connected after spawning and `Spawner.spawned` are not repeated: connect inside the object's own scene.
- **Node names are the identity.** Renaming or moving an object in a released level makes old saves forget it; the object then starts fresh. New objects are no problem.
- **No saving** in menus, while loading, or once the player is dead: `save_game()` returns false.
- **Starting a new game** (`SignalBus.game_started`, also Restart) forgets the run in memory; the file stays until the next save. The menu asks before it overwrites a used slot.
- Automatic and manual saves share the slot being played.
- **Files:** `user://saves/slot_1.save`, plus `.bak` with the previous save, which is used when the main file is missing or damaged. Save files cannot bring scripts or scenes of their own.

## Code API
- `save_game(player_position := Vector2.INF) -> bool`, `load_game(slot) -> bool`, `can_save() -> bool`.
- `has_save(slot)`, `has_any_save()`, `has_run_save()` (this run has a point to return to), `get_latest_slot()` (0 = none), `get_slot_info(slot)` (`level`, `play_time`, `saved_at`; `{}` = empty), `delete_save(slot)`.
- `current_slot`, `play_time`, `save_on_arrival()` (save once the next level is ready), `config`, `save_dir` (test scenes).

## Emitted Signals
- **SignalBus:** `game_saved(slot)` (show "Saved", play a sound), `game_loaded(slot)` (level ready and restored).

## UI (`scenes/ui_core/`)
- `MainMenu`: `ContinueButton` (newest save; hidden without one), `LoadButton` (several slots only), and the `SaveSlotPanel`. Play! becomes New Game once there is a save.
- `SaveSlotPanel.tscn` + `SaveSlotEntry.tscn` (`features/scripts/ui/`): one row per slot with level, play time, date and Delete. Overwriting and deleting need a second press. Texts are exports; the art slots are those of the `ArtButton`s and the `ArtPanel`.

## Blueprint
`tests/save/SaveTestMenu.tscn` (template only): main menu with three slots, leading to two levels with every trigger, a door saved through `properties`, and a spawner. `SaveTest.tscn` starts in level 1 directly. Key 6 switches the file format.
