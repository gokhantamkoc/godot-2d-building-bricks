---
name: gd-ui-advanced-hud
description: Configurable HUD (extends BasicHud) where drop-in HudStatBar bars (health, mana, energy, any stat) and HudStatusRow buff/debuff rows are laid out freely; fed from SignalBus. Also world-space enemy/boss bars. Invoke when a game shows player health, resources, or status effects.
---

# Advanced HUD Brick

## Parts (`features/scripts/ui/`, scenes in `scenes/ui_core/`)
| Part | Scene / script | Role |
|---|---|---|
| `AdvancedHud` | `AdvancedHud.tscn` / `AdvancedHud.gd` (extends `BasicHud`) | Level/score/best labels + the only SignalBus listener; feeds every bar and status row below it. Ships with one health bar and one status row. |
| `HudStatBar` | `HudStatBar.tscn` / `HudStatBar.gd` | One bar for one `stat`. Smooth fill, delayed damage trail, value text, low-value pulse. |
| `HudIconBar` | script only (`HudIconBar.gd`, extends `HBoxContainer`) | One `stat` as a row of icons (hearts, lives, shields): full / empty texture per slot, pop on change. |
| `HudStatusRow` | script only (`HudStatusRow.gd`, extends `Container`) | Attach to any container (`HFlowContainer`, `HBoxContainer`, `VBoxContainer`); shows buffs/debuffs with countdown. |
| `HudStatusEntry` | `HudStatusEntry.tscn` / `HudStatusEntry.gd` | One status in a row (icon, name, time, stacks). Restyle the scene or set another `entry_scene`. |

## Setup Instructions
1. In `Main.tscn`, instance `res://scenes/ui_core/AdvancedHud.tscn` under `UILayer` **instead of** `BasicHud.tscn`.
2. Lay out the HUD for the game (open `AdvancedHud.tscn`, or turn on Editable Children on the instance):
   - Add a bar per stat: instance `HudStatBar.tscn` anywhere below `AdvancedHud`, set `stat` (`&"health"`, `&"mana"`, `&"energy"`, or the `stat` of any `StatPoolComponent`) and `custom_minimum_size`. Several bars may show the same stat.
   - Hearts / lives: add an `HBoxContainer` with `HudIconBar.gd`, set `stat`, `icon_full`, `icon_empty` (art slots, empty in the template: it shows "2 / 3" text until `icon_full` is set), `units_per_icon` (1 heart = 1 hp, or 20 hp per heart) and `icon_size`. `pop_scale` punches the icon that changed (1 = off). A `source` (HealthComponent / StatPoolComponent) makes it follow that node instead.
   - Status rows: the scene has `StatusRow` (`ICON_AND_LABEL`). Add more containers with `HudStatusRow.gd` for other places or modes.
   - Bars and rows added at runtime: call `rescan()`.
3. Value sources: the player's `HealthComponent` (`gd-combat-health`) and `StatPoolComponent`s (`gd-rpg-stat-pool`) emit the SignalBus events by themselves (body in group `player`). Statuses are emitted by game code (see Signals).
4. **Enemy / boss world bar:** instance `HudStatBar.tscn` as a child of the enemy body (it follows the body), set `source` to its `HealthComponent`, a small `custom_minimum_size` (e.g. 64x8) and offsets above the sprite, `value_format = NONE`, `reveal_on_change = true` (hidden until the first hit). A boss bar can sit inside the HUD with `source` set from code.
5. Leave art slots empty; list them in `ACTIVE_FEATURES.md`.

## HudStatBar exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `stat` | `&"health"` | Stat shown. |
| | `source` | empty | `HealthComponent` / `StatPoolComponent` to follow directly. Empty = fed by AdvancedHud. |
| Value Text | `value_format` | `CURRENT_MAX` | `NONE`, `CURRENT_MAX` ("80 / 100"), `CURRENT` ("80"), `PERCENT` ("80%"). |
| Motion | `smooth_speed` | `12` | Fill follow speed (0 = instant). |
| Motion | `show_trail`, `trail_delay`, `trail_speed`, `trail_color` | `true`, `0.4` s, `0.8` bars/s, yellow | Damage trail: waits, then catches up. `trail_color` tints only the theme fallback. |
| Warning | `warning_threshold`, `warning_color`, `warning_pulse_speed` | `0.25`, red, `3` | Fill pulses at or below this ratio (0 = off). |
| World Bar | `reveal_on_change` | `false` | Hidden until the value first changes. |

Art slots (child nodes of the bar scene): `ArtTrail.texture_under` (background/frame), `ArtTrail.texture_progress` (trail), `ArtFill.texture_progress` (fill), `ArtFill.texture_over` (overlay). Until `ArtFill.texture_progress` is set, the theme's `ProgressBar` look is used (`FallbackTrail` + `FallbackFill`). API: `set_values(current, max, instant := false)`, `get_ratio()`.

## HudStatusRow exports
- `display_mode`: `LABEL` (name + time, stacks as "x3" after the name), `ICON_AND_LABEL` (icon with cooldown sweep and stacks, name + time beside it), `ICON` (icon with time and stacks on it). A status without an icon is always shown as `LABEL`.
- `entry_scene` (default `HudStatusEntry.tscn`), `buff_color`, `debuff_color` (name tint).
- Timed statuses count down here (pause and hitstop stop them) and disappear at 0. Time text: `1:15`, `13s`, `4.3s`. Duration 0 = no timer, stays until removed.
- Entry art slots: `Frame.texture_frame` (`ArtPanel`), `IconBox/Sweep.texture_progress` (radial cooldown sweep, clockwise).
- API: `apply_status(id, name, icon, duration, stacks, is_debuff)`, `remove_status(id)`, `clear()`, `has_status(id)`.

## Signals Listened (SignalBus)
- `player_health_changed(current, max)` -> bars and icon bars with `stat = &"health"`.
- `player_stat_changed(stat, current, max)` -> bars with that `stat`.
- `status_applied(status_id, display_name, icon, duration, stacks, is_debuff)`: adds a status to every row, or refreshes its timer and stacks when the id is already shown. Example: `SignalBus.status_applied.emit(&"poison", "Poison", poison_icon, 6.0, 2, true)`.
- `status_removed(status_id)`: removes it from every row. Both come from the player's `StatusEffectsComponent` (`gd-rpg-status-effects`); game code can also emit them itself.
- Plus BasicHud's `score_changed`, `level_completed`, `game_started`.

## Blueprint
`tests/hud/AdvancedHudTest.tscn` (template only): health/mana/energy bars, the three status row modes, an enemy world bar. Keys: 1 hurt, 2 heal, 3 cast (mana), 4 sprint (energy), 5–9 statuses (timed, stacking, no timer, long, no icon), 0 clear, E hit enemy, R reset.
