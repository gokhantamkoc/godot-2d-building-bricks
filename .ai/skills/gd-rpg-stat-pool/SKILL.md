---
name: gd-rpg-stat-pool
description: Generic spendable, regenerating resource (mana, energy, stamina, ammo, fuel) for any entity; the player's pools feed AdvancedHud bars through SignalBus. Invoke when abilities, sprinting, or shooting cost a resource.
---

# Stat Pool Brick

## Setup Instructions
1. Add a `Node` with `StatPoolComponent` (`res://features/scripts/rpg/StatPoolComponent.gd`) under the entity's `Components` node (or directly under the entity). One component per resource; give each a clear node name (`Mana`, `Energy`).
2. Set `stat` to the resource name. A `HudStatBar` with the same `stat` inside `AdvancedHud` shows it (`gd-ui-advanced-hud`).
3. Spend from gameplay code: `if mana.spend(25.0): cast_fireball()`. Restore from pickups or potions: `mana.restore(30.0)`.
4. Configure per genre:
   - **Mana (RPG):** `max_value = 100`, `regen_per_second = 5–10`, `regen_delay = 1.0`
   - **Stamina / sprint energy:** `max_value = 50–100`, `regen_per_second = 25–40`, `regen_delay = 0.5`
   - **Ammo / fuel (no regen):** `regen_per_second = 0`, refill through `restore()`

## Exports
| Variable | Default | Purpose |
|---|---|---|
| `stat` | `&"mana"` | Resource name (HUD bars and signals use it). |
| `max_value` | `100` | Lowering it clamps `current`. |
| `start_full` | `true` | `false` starts at 0. |
| `regen_per_second` | `10` | 0 = no regeneration. |
| `regen_delay` | `1.0` s | Pause after each `spend()` before regeneration resumes. |
| `player_group` | `&"player"` | An entity in this group emits `SignalBus.player_stat_changed`. |

## Code API
- `spend(amount) -> bool`: spends only if there is enough (all or nothing).
- `can_spend(amount) -> bool`, `restore(amount) -> float` (amount actually added), `get_ratio()`.
- Read: `current`, `max_value`, `is_player`.
- `save_state()` / `load_state(data)`: called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `value_changed(stat, current, max_value)`: on start (deferred, after the HUD is ready), spend, restore, regeneration, and `max_value` change.
- `depleted(stat)`: reached 0 through `spend()`.
- **SignalBus (player only):** `player_stat_changed(stat, current, max_value)` (AdvancedHud listens).

## Blueprint
`tests/hud/AdvancedHudTest.tscn` (template only): `Mana` (3 casts for 25) and `Energy` (4 sprints for 20, fast regen) on the player.
