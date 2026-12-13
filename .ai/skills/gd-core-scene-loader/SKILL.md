---
name: gd-core-scene-loader
description: Reference for the pre-installed SceneLoader autoload and LoadingScreen (low-pressure loading screen with progress and tips). Read whenever a game changes scenes, adds levels, or needs resources preloaded before gameplay.
---

# Scene Loader & Loading Screen (Pre-installed — Do Not Recreate)

## Rule
Every scene change goes through `SceneLoader.change_scene(path)`. Never call `get_tree().change_scene_to_file()` from gameplay or UI. Exception: restarting the same scene (`SignalBus.restart_requested`) and loading a save of the running level (`SaveManager.load_game`), both an instant reload. `SaveManager` remembers the level being left on `loading_started` (`gd-core-save`).

## SceneLoader (Autoload, `features/scripts/core/SceneLoader.gd`)
- `change_scene(scene_path, extra_resources := [])`
  1. shows the loading screen on CanvasLayer 128 and caps the frame rate,
  2. frees the current scene **before** loading (two levels never share RAM),
  3. loads the scene and the `extra_resources` on a background thread with real progress,
  4. waits for `minimum_display_time` (and a key press when `wait_for_input` is on), then switches.
- `get_resource(path)`: an extra resource preloaded by the last call (e.g. an enemy `PackedScene` spawned later). Kept in RAM until the next transition.
- `loading_screen_path`: the loading screen scene used by the next transitions (default `res://scenes/ui_core/LoadingScreen.tscn`). Point it at an inherited copy to change images/tips, e.g. per chapter.
- `is_loading`: true during a transition. New calls are ignored and the pause key is disabled.
- Signals: `SignalBus.loading_started(path)`, `SignalBus.loading_finished(path)`.

## LoadingScreen (`scenes/ui_core/LoadingScreen.tscn`, script `features/scripts/ui/LoadingScreen.gd`)
Plain Controls only (backdrop, optional image, tip, progress bar or art progress bar, status line): no shaders, particles or animations. Configure it in the scene's inspector:

| Export | Default | Purpose |
|---|---|---|
| `backgrounds` | empty | Simple, small images; one random per load. Empty = solid backdrop. Leave empty for the developer. |
| `tips` | 2 generic template tips | Short lines that teach the game while loading. A random one first; the player browses with Left / Right (no automatic rotation). Replace them per game. |
| `tip_prefix` / `tip_hint` | `"Tip: "` / `"Left / Right: more tips"` | Tip formatting; the hint line shows when there is more than one tip. |
| `previous_tip_action` / `next_tip_action` | `ui_left` / `ui_right` | Input actions that browse the tips. |
| `minimum_display_time` | 1.5 s | Never flashes; gives time to read a tip. |
| `wait_for_input` | off | Shows `continue_text` and waits for any key / click / joypad button (the tip keys only browse tips). |
| `loading_max_fps` | 30 | Frame-rate cap while loading (restored to the player's setting after). 0 = no cap. |
| `art_progress_bar` | `ArtProgressBar` (empty textures) | Optional `TextureProgressBar`; replaces the plain `progress_bar` once its `texture_progress` is set. Leave empty for the developer. |

## Usage
```gdscript
SceneLoader.change_scene("res://scenes/generated/Main.tscn")
SceneLoader.change_scene(next_level_path, ["res://enemies/Boss.tscn", "res://music/boss.ogg"])
var boss_scene := SceneLoader.get_resource("res://enemies/Boss.tscn") as PackedScene
```

## Blueprint
`tests/loading/LoadingTest.tscn` (template only): reloads itself through `SceneLoader` with an inherited screen (`LoadingTestScreen.tscn`) that has a sample background, test tips and `minimum_display_time` 4 s. Keys 1 / 2 call `SceneLoader.change_scene` (`_reload()` in `LoadingTest.gd`).
