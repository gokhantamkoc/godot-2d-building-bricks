---
name: gd-combat-projectile
description: Shooting for players, enemies, turrets, and traps. ProjectileShooter aims (facing, mouse / right stick, nearest target, fixed) and fires with fire rate, spread, bursts, charge shots, stat cost, and magazine + reload; Projectile flies straight, in an arc, or homing, and can pierce, bounce, and explode. Invoke for guns, bows, grenades, magic bolts, missiles, bullet patterns, and ranged enemies.
---

# Projectile Shooter Brick

Two scripts: `ProjectileShooter` is the weapon (a node on the body), `Projectile` is what it fires (the root of its own scene). Hits go through `Hurtbox` and `HealthComponent` (`gd-combat-hitbox`, `gd-combat-health`).

## Setup Instructions
1. **Projectile scene**, one per type (`Bullet.tscn`, `Arrow.tscn`, ...):
   ```
   Bullet (Area2D, res://features/scripts/combat/Projectile.gd)   collision_layer = 0, collision_mask = the hurtbox layer
     AnimatedSprite2D     <- art slot stays empty, art faces right; plays "fly" and "impact" if they exist
     CollisionShape2D     <- shape stays empty (until then it flies as a thin ray)
     SoundComponent       <- optional: sounds[&"impact"], [&"hit"], [&"bounce"], [&"explode"]; realistic_distance = false
     GenericParticles2D   <- optional: a TRAIL, or SPARKS / EXPLOSION with burst_actions = [&"impact"] / [&"explode"]
   ```
   Set `damage` and `knockback_force` here (inherited from `Hitbox`).
2. **Shooter:** add a `Node` with `ProjectileShooter` (`res://features/scripts/combat/ProjectileShooter.gd`) under the body's `Components`, next to its mover, `HealthComponent` and `StatPoolComponent`s. A turret or trap can be any `Node2D` with the shooter directly under it.
3. Set `projectile_scene`, and `target_groups` (`[&"enemy"]` for the player, `[&"player"]` for enemies).
4. **Muzzle:** either `muzzle_distance` (px from the body along the aim), or a `Marker2D` on the body in `muzzle`. Keep the marker inside or close to the body's shape, so it cannot poke through a thin wall.
5. **Input:** `fire_action` is `action_secondary` (Shift / gamepad X). The template binds no mouse button; for mouse aiming add Left Mouse Button to that action in the Input Map. `SideScrollerMover` uses `action_secondary` for its dash: with both on one player, make a new action (e.g. `fire`) and set it in `fire_action`.
6. **Walls** are bodies on the projectile's `wall_mask` (layer 1). Character bodies are never walls; they are only hit through a `Hurtbox`. One-way platforms stop projectiles from both sides; put them on another layer if shots should pass.
7. **Rapid fire:** every pellet and bullet counts, unless the target has an invulnerability buff (`gd-rpg-status-effects`). Give it to the player and to bosses, not to common enemies.

## Presets (everything not listed stays at its default)
| Weapon | Shooter | Projectile |
|---|---|---|
| Top-down / twin-stick gun | `aim_mode = MOUSE_OR_STICK`, `fire_rate = 8`, `inaccuracy_degrees = 5` | `speed = 900` |
| Platformer blaster | `aim_mode = FACING`, `hold_to_fire = false` | |
| Space shooter | `aim_mode = FIXED`, `default_direction = Vector2(0, -1)` | `wall_mask = 0` |
| Shotgun | `projectiles_per_shot = 8`, `spread_degrees = 24`, `fire_rate = 1.5` | `lifetime = 0.4`, low `damage` |
| Burst rifle | `burst_count = 3`, `burst_interval = 0.08`, `fire_rate = 2.5` | |
| Charge shot | `charge_time = 0.8` | `pierce = 2` |
| Magic bolt | `cost_stat = &"mana"`, `cost_per_shot = 20` | `homing_turn_rate = 200` |
| Pistol with ammo | `magazine_size = 12`, `cost_stat = &"ammo"`, `reload_action` | |
| Bow (side view) | `hold_to_fire = false`, `fire_rate = 1.5` | `fall_gravity = 500` |
| Grenade (side view) | `hold_to_fire = false`, `default_direction = Vector2(1, -1)` | `fall_gravity = 700`, `bounces = -1`, `bounce_keep = 0.6`, `lifetime = 1.8` (fuse), `explosion_radius = 90` |
| Homing rocket | `projectiles_per_shot = 3`, `spread_degrees = 70` | `homing_turn_rate = 260`, `explosion_radius = 50`, `linger_time = 0.5` (trail fades) |
| Turret / ranged enemy | `trigger = AUTO`, `aim_mode = NEAREST_TARGET`, `target_range = 400`, `fire_rate = 0.8` | `speed = 260` |
| Boss ring | `trigger = AUTO`, `aim_mode = FIXED`, `projectiles_per_shot = 12`, `spread_degrees = 360` | `speed = 200` |

**Several weapons:** one `ProjectileShooter` per weapon, all with `enabled = false` except the one in hand; switch with `enabled`. The HUD magazine follows.

## ProjectileShooter exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `projectile_scene` | empty | Root must be a `Projectile`. |
| | `muzzle`, `muzzle_distance` | empty, `0` px | Start point; empty = the body's position. The distance is flown through, so walls in between still stop it. |
| | `target_groups` | `[]` | Who is hit and targeted. Empty = the projectile's own `target_groups`. Required for `NEAREST_TARGET` and homing. |
| | `projectile_parent` | empty | Empty = the body's parent. |
| Trigger | `trigger` | `INPUT` | `INPUT`, `AUTO` (whenever it can), `CODE`. |
| Trigger | `fire_action`, `hold_to_fire` | `&"action_secondary"`, `true` | Off = one shot or burst per press. |
| Trigger | `enabled` | `true` | Off = holstered. |
| Aim | `aim_mode` | `FACING` | `FACING` (from the mover next to it), `MOUSE_OR_STICK` (switches to the one used last), `NEAREST_TARGET`, `FIXED` (the muzzle's +X axis, else `default_direction`). |
| Aim | `default_direction` | `(1, 0)` | Aim until something else sets it. Use `(0, 1)` with `TopDownMover`, which starts facing down. |
| Aim | `target_range`, `need_line_of_sight`, `sight_mask` | `400` px, `true`, layer 1 | `NEAREST_TARGET` only. Without a target `AUTO` holds fire; the player's shots keep the last aim until the body turns. |
| Aim | `stick_deadzone`, `joypad_device` | `0.3`, `0` | |
| Fire | `fire_rate` | `4` /s | Shots or bursts per second, at most one per physics frame. |
| Fire | `projectiles_per_shot`, `spread_degrees` | `1`, `0` | Even fan; 360 = full circle. |
| Fire | `inaccuracy_degrees` | `0` | Random error per projectile. |
| Fire | `burst_count`, `burst_interval` | `1`, `0.08` s | `fire_rate` counts from the last shot of a burst. |
| Charge | `charge_time` | `0` s | Hold to charge, release to fire; 0 = off. `AUTO` fires at full charge. |
| Charge | `charge_damage`, `charge_speed`, `charge_size` | `3`, `1.5`, `2` | Multipliers at full charge; a tap is 1. Size also scales the hit shape and the explosion. |
| Ammo | `cost_stat`, `cost_per_shot` | `&""`, `1` | Spent from the `StatPoolComponent` with that `stat`. A shot with several projectiles costs once; each shot of a burst costs. |
| Ammo | `magazine_size`, `reload_time`, `auto_reload` | `0`, `1.2` s, `true` | 0 = no magazine. |
| Ammo | `reload_action` | `&""` | Input action for reloading by hand. |
| Ammo | `magazine_stat`, `player_group` | `&"magazine"`, `&"player"` | Stat name of the player's magazine in the HUD. |

**Magazine and `cost_stat` together:** the pool holds all rounds, including those in the magazine, and a reload fills up to what the pool can still pay for. Refill it with a `Pickup` (`restore_stat = &"ammo"`).

## Projectile exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| Hitbox | `damage`, `knockback_force`, `target_groups` | `10`, `250`, `[]` | Knockback pushes along the flight, for explosions away from the centre. |
| Flight | `speed`, `lifetime` | `600` px/s, `2` s | Range = speed × lifetime. |
| Flight | `fall_gravity` | `0` px/s² | Arc for arrows and grenades. |
| Flight | `rotate_to_flight` | `true` | |
| Homing | `homing_turn_rate`, `homing_range` | `0` °/s, `400` px | 0 = off. Low values make wide curves. |
| Walls | `wall_mask` | layer 1 | 0 = flies through walls. |
| Walls | `bounces`, `bounce_keep` | `0`, `1` | -1 = endless until `lifetime`. `bounce_keep` = speed kept. |
| Impact | `pierce` | `0` | Targets it passes through before it ends on one. |
| Impact | `explosion_radius` | `0` px | Ends with an explosion (target, wall, or end of `lifetime`) that deals `damage` once to everyone in `target_groups` inside it, also behind walls, never to the shooter. |
| Impact | `linger_time` | `0` s | Stays in place for the "impact" animation and a fading trail. |

## Behaviour
- The whole path of every frame is swept, so fast projectiles do not skip thin walls or small targets.
- Finished projectiles are hidden and reused by their shooter. Projectiles in the air fly on when the shooter dies and then free themselves.
- A dead body (`HealthComponent`) does not shoot. Pause and hitstop freeze projectiles, cooldowns and reloads.

## Code API
- **Shooter:** `fire(direction := ZERO) -> bool` (one shot now, skips charging), `press()` / `release()` (hold the trigger with `trigger = CODE`: AI, charge shots), `reload() -> bool`.
- Read: `aim_direction`, `target`, `rounds`, `is_reloading`, `charge` (0..1), `is_charging`.
- **Projectile without a shooter:** add it to the tree, then `launch(from, direction, shooter_body)`. `detonate()` ends it now.
- Inside `body_entered` / `area_entered` callbacks use `shooter.fire.call_deferred()`; new nodes cannot be added there.
- `save_state()` / `load_state(data)`: called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- **Shooter:** `fired(projectile)`, `aim_changed(direction)`, `ammo_changed(rounds, magazine_size)`, `reload_started(seconds)`, `reload_finished`.
  - Rotate a weapon sprite: `shooter.aim_changed.connect(func(dir): gun.rotation = dir.angle())`.
  - Recoil shake: `shooter.fired.connect(func(_p): SignalBus.camera_shake_requested.emit(0.15, 0.1))`.
- `action_triggered(action)` (auto-wired by `Player.gd`; SoundComponent and particles use the same names): `&"shoot"`, `&"empty"` (once per trigger pull), `&"reload_start"`, `&"reload_end"`, `&"charge_start"`, `&"charge_full"`.
- **Projectile:** `hit(hurtbox)` (damage applied), `wall_hit(collider, at, normal)` (also on bounces: break a tile, shatter a wall), `action_triggered`: `&"hit"`, `&"impact"` (wall), `&"bounce"`, `&"explode"`, `&"expire"`.
  - Projectiles are reused: do not connect to them in `fired`, or the connections pile up. Put a script on the projectile scene's child instead.
- **SignalBus (player only):** `player_stat_changed(&"magazine", rounds, magazine_size)`: a `HudStatBar` or `HudIconBar` with `stat = &"magazine"` in `AdvancedHud` shows it.

## Blueprint
`tests/projectile/ProjectileTest.tscn` (template only), projectiles in `samples/`: eight player weapons (gun with magazine, shotgun, burst, charge, homing rockets for mana, ricochet, bow, grenades), a turret with line of sight, and a trap that fires rings.
