---
name: gd-combat-hitbox
description: Area2D pair for dealing and receiving damage. Hitbox carries damage and knockback and picks targets by physics layers and groups; Hurtbox forwards hits to HealthComponent. Invoke for melee attacks, contact damage, and spikes and hazards. Projectiles have their own brick (gd-combat-projectile).
---

# Hitbox / Hurtbox Brick

## Setup Instructions
1. **Hurtbox** (what can be hit): add an `Area2D` with `Hurtbox` (`res://features/scripts/combat/Hurtbox.gd`) as a **direct child of the body** (an `Area2D` under the plain `Components` node would not move with the body), plus a `CollisionShape2D` child (`shape` stays empty). It finds the body's `HealthComponent` by itself (body or `Components`), or set `health_component`.
2. **Hitbox** (what hurts): add an `Area2D` with `Hitbox` (`res://features/scripts/combat/Hitbox.gd`) plus a `CollisionShape2D` (`shape` stays empty):
   - **Melee weapon:** child of the attacker; `active = false`, `rehit_delay = 0` (each target once per swing). Open the attack window from code with `hitbox.activate_for(0.15)`, or key `active` on an `AnimationPlayer` track. Move/rotate it with `facing_changed`.
   - **Contact damage (enemy body):** child of the enemy; `active = true`, `rehit_delay = 0.5`, `target_groups = [&"player"]`.
   - **Hazard (spikes, lava):** anywhere in the level; `target_groups` empty hurts everyone.
3. **Who hits whom = physics layers + groups:**
   - Layers do the cheap pre-filter: put every Hurtbox on a "hurtbox" layer (`collision_mask = 0`) and give every Hitbox that layer in its `collision_mask` (`collision_layer = 0`). Use separate layers (e.g. "player hurtbox", "enemy hurtbox") if you want to skip group checks entirely.
   - Groups pick the targets: `target_groups` lists groups of the hurtbox's body (or of the hurtbox itself, e.g. a `weak_spot` group). The player is in `player`; put enemies in `enemy`, allies in `ally`, breakables in `breakable`...
   - A hitbox never hits its own `source` (defaults to its parent).

## Exports
**Hitbox:** `damage = 10`, `knockback_force = 250` px/s (pushed away from the hitbox position), `target_groups: Array[StringName] = []` (empty = everyone but the source), `active = true` (off = no damage, monitoring stops), `rehit_delay = 0.5` s (same hurtbox again while it stays inside; `0` = once per activation).

**Hurtbox:** `health_component` (auto-found if empty).

## Behaviour
- The Hitbox checks its overlapping hurtboxes every physics frame while active. A hit the HealthComponent rejects (invulnerable, dead) is not counted, so contact damage lands again as soon as invulnerability ends.
- Turning `active` on resets the per-target memory (a new swing can hit everyone again). `activate_for()` restarts the window if called again.
- The Hurtbox does not monitor (`monitoring = false`); a dead body's hurtboxes are switched off by `HealthComponent`.

## Code API
- `Hitbox.activate_for(seconds)`, `Hitbox.active`, `Hitbox.source`, `Hitbox.get_knockback(target_position)` (override it in a subclass for another push direction; `Projectile` does).
- `Hurtbox.receive_hit(hitbox) -> bool`, `Hurtbox.is_in_any_group(groups)`, `Hurtbox.body`.

## Emitted Signals
- `Hitbox.hit(hurtbox)`: after damage was applied (play a hit spark, count combos).
- `Hurtbox.hurt(hitbox, applied)`: every hit attempt, also when invulnerable (`applied = false`) or without a HealthComponent.

## Blueprint
`tests/combat/CombatTest.tscn` (template only): WASD/arrows move, Space dash, J sword swing (attack window), H heal, K kill the player, R reset. Hurtboxes on layer 3, hitboxes scan mask 3; groups `player` / `enemy` decide targets; the spikes hit both sides.
