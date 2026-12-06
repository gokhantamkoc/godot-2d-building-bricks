---
name: gd-ui-countdown
description: Pre-start countdown overlay ("3, 2, 1, GO!") with optional "press to start" prompt; pauses the game until it ends and plays again on every restart. Invoke for runners, racers, arcade and party games that should not start the moment the scene loads.
---

# Countdown Overlay

## Setup Instructions
1. Instance `res://scenes/ui_core/CountdownOverlay.tscn` (script `res://features/scripts/ui/Countdown.gd`) under `UILayer` in `Main.tscn`, after the HUD so it draws on top.
2. Gameplay needs no wiring: while the countdown runs the SceneTree is paused (`pause_tree`) and `GameState.is_game_active` is false (no pause menu). At the end the tree runs and `SignalBus.countdown_finished` is emitted (start music, show a hint...).
3. Restart reloads the scene, so the countdown (and the prompt) play again on every run.
4. Look: the number uses the theme variation `CountdownLabel` (big, outlined), the prompt uses `TitleLabel` (`gd-core-ui-theme`).
5. Sounds: register `countdown_step` and `countdown_go` with `AudioManager.register_sfx()` (empty = silent).
6. Presets:
   - **Racer / runner:** defaults (`3, 2, 1, GO!`, 1 s each)
   - **Party / kids game:** `wait_for_start = true` (`start_action = ui_accept`: Enter, Space, gamepad A), `prompt_text = "Press A to start"`
   - **Quick arcade restart:** `steps = ["Ready", "GO!"]`, `step_time = 0.6`

## Exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `steps` | `["3","2","1","GO!"]` | One text per step; the last is the go step. |
| | `step_time` | `1.0` s | Time per step. |
| | `autostart` | `true` | Starts after the scene is ready (else `start()`). |
| | `pause_tree` | `true` | Pause the game until done. |
| Press To Start | `wait_for_start`, `start_action`, `prompt_text` | `false`, `ui_accept`, `"Press Start"` | Pulsing prompt; counting starts on the action. |
| Feel | `pop_scale` | `1.8` | Each step pops in from this scale and fades out. |
| Feel | `step_sfx`, `go_sfx` | `countdown_step`, `countdown_go` | `SignalBus.sfx_requested` names. |
| Nodes | `step_label`, `prompt_label` | scene labels | |

## Code API
`start()`, `is_running`.

## Emitted Signals
- `step_shown(index, text)`, `finished`.
- **SignalBus:** `countdown_finished`, `sfx_requested(step_sfx / go_sfx)`.

## Blueprint
`tests/integration/lane_runner/LaneRunnerTest.tscn` (template only).
