---
name: gd-combat-health
description: Hit points, knockback, and configurable death for any CharacterBody2D (player, enemy, NPC). Invoke whenever something can take damage, heal, or die. Pair with gd-combat-hitbox.
---

# Health Brick

## Setup Instructions
1. Add a `Node` with `HealthComponent` (`res://features/scripts/combat/HealthComponent.gd`) under the body's `Components` node (or directly under the `CharacterBody2D`).
2. Add a `Hurtbox` (`gd-combat-hitbox`) as a direct child of the body so hits reach it. Code can also call `take_damage()` directly (traps, falling, poison).
3. Put the player body in group `player` (the Player contract already does). Only then are the SignalBus player events emitted; enemies stay local.
4. Configure the `@export`s for the genre:
   - **Action / top-down player:** `hit_shake_intensity = 0.5`, `hit_hitstop = 0.08`, `death_action = DISABLE_COLLISIONS`
   - **Common enemy:** `max_health = 30–50`, `death_action = FREE`, `free_delay` = length of the "die" animation
   - **Boss / heavy:** `knockback_resistance = 0.8–1.0`, bigger `max_health`
   - **Platformer / side view:** `death_gravity = 2100` (matches the default fall of `SideScrollerMover`), so a body killed in the air falls and lands instead of hanging there. `collision_mask` is never cleared, so the floor still holds it

5. **Invulnerability is a buff, not a setting here:** every hit counts until the actor gets one from `StatusEffectsComponent` (`gd-rpg-status-effects`). Give the player its "protected after a hit" buff there.

## Exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| Health | `max_health` | `100` | Health starts full. Lowering it clamps `current_health`. |
| Health | `player_group` | `&"player"` | Bodies in this group emit the SignalBus player events. |
| Knockback | `knockback_resistance` | `0.0` | 0 = full knockback, 1 = immovable. |
| Knockback | `knockback_friction` | `1600` px/s² | How fast the push fades. |
| Hit Feedback | `hit_shake_intensity`, `hit_shake_duration` | `0`, `0.25` | `SignalBus.camera_shake_requested` per hit (0 = off). |
| Hit Feedback | `hit_hitstop` | `0` s | `SignalBus.hitstop_requested` per hit (0 = off). |
| Death | `death_action` | `DISABLE_COLLISIONS` | `NOTHING`, `DISABLE_COLLISIONS` (body `collision_layer = 0`, hurtboxes off), `FREE` (disable, then `queue_free` the body). |
| Death | `free_delay` | `0.6` s | Time for the die animation/sound before `FREE`. |
| Death | `stop_state_drivers_on_death` | `true` | Disables sibling components that emit `state_changed` (movers, AI) so they stop moving the body and do not override the "die" animation. |
| Death | `death_gravity` | `0` px/s² | Side view: gravity for a dead body until it lands, since its mover is off. 0 = it stays where it died (top-down). Has no effect with `stop_state_drivers_on_death = false`. |

## Behaviour
- **Knockback** moves the body itself with `move_and_collide` (sliding along walls) while it fades; the body's `velocity` is untouched, so any mover keeps working. Grid-snapped movers walk back to their grid target.
- Damage is ignored while dead or invulnerable; `take_damage()` returns whether it was applied.
- Pausing stops knockback (it runs in `_physics_process`); a hitstop freezes it too.

## Code API
- `take_damage(amount, knockback := Vector2.ZERO, source: Node = null) -> bool`: `knockback` is a velocity (direction * px/s).
- `heal(amount) -> float` (amount actually healed), `kill()` (ignores invulnerability). Respawn or dodge protection: apply a buff (`gd-rpg-status-effects`).
- Read: `current_health`, `max_health`, `is_dead`, `is_player`, `invulnerable` (set by `StatusEffectsComponent`), `get_health_ratio()` (0..1, for bars).
- `save_state()` / `load_state(data)` / `is_gone()` (a dead actor): called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `health_changed(current, max_value)`: on start (deferred, after the HUD is ready), damage, heal, and `max_health` change.
- `damaged(amount, source)`, `healed(amount)`, `died`.
- `action_triggered(action)` (auto-wired by `Player.gd` / `SoundComponent`): `&"hurt"` on a non-lethal hit, `&"heal"`.
- `state_changed(new_state)`: `&"die"` on death (Player.gd plays the "die" animation, SoundComponent plays `sounds[&"die"]`).
- **SignalBus (player only):** `player_health_changed(current, max)` (HUD listens), `player_died` (GameState -> `game_over`).

## Blueprint
`tests/combat/CombatTest.tscn` (template only): player with sword, three enemies (plain, contact-damage Brute, immovable Tank) and spikes. See `gd-combat-hitbox`.
