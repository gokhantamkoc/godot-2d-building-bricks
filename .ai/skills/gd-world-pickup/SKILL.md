---
name: gd-world-pickup
description: Area2D collectibles (coins, keys, potions, mana orbs, ammo, loot drops) with optional score / heal / restore / inventory-tally effects, pickup- and player-side magnet, collect pop + sound, idle bob, despawn, respawn, and drop pop-out. Invoke whenever the player collects things.
---

# Pickup Brick

## Setup Instructions
1. Make one scene per pickup type (`Coin.tscn`, `Key.tscn`, ...), root `Area2D` with `Pickup` (`res://features/scripts/world/Pickup.gd`):
   ```
   Coin (Area2D, Pickup.gd)
     AnimatedSprite2D     <- art slot stays empty; "idle" / "collect" animations play if they exist
     CollisionShape2D     <- shape stays empty
     SoundComponent       <- sounds[&"collect"] stays empty; realistic_distance = false (one private bus per pickup is too many)
   ```
   The `Area2D` `collision_mask` must include the player's body layer (default layer 1 works).
2. Set `item_id` / `amount` and turn on only the effects the game needs (all off by default, so a plain pickup only emits signals):
   - **Coin / gem:** `score_value = 10`, `add_to_inventory = true` (if coins are spent later), `magnet_radius = 50`
   - **Key:** `add_to_inventory = true`; doors check `GameState.has_item(&"key")` / `spend_item(&"key")`; `accept_magnets = false`, `collect_effect = FLY_UP`
   - **Health potion:** `heal_amount = 25`; arena health pack: `respawn_time = 10`
   - **Mana orb / ammo box:** `restore_stat = &"mana"` (the `stat` of a `StatPoolComponent`, `gd-rpg-stat-pool`), `restore_amount = 30`
   - **Shield / buff potion:** `status_effect` = a `StatusEffect` resource (`gd-rpg-status-effects`)
   - **Enemy loot:** `despawn_time = 8`, `blink_time = 2`; spawn with `Pickup.spawn_drop()` (below)
3. Custom actions: connect the pickup's `collected` signal in the inspector (Node > Signals) or from code, or listen to `SignalBus.item_collected` anywhere.
4. **Player magnet (optional):** add `PickupMagnet` (`res://features/scripts/world/PickupMagnet.gd`) under `Player/Components`, set `radius` (grow it for a magnet power-up; 0 or `enabled = false` turns it off). Pickups with `accept_magnets` use the larger of their own `magnet_radius` and the magnet's `radius`.
5. **Loot drops:** `Pickup.spawn_drop(COIN_SCENE, enemy.global_position, get_parent(), 3)`, e.g. from `HealthComponent.died`. Safe in physics callbacks (deferred). Returns the pickups.

## Exports (every game-feel feature can be switched off)
| Group | Variable | Default | Purpose |
|---|---|---|---|
| Item | `item_id`, `amount` | `&"coin"`, `1` | Sent with every collect. |
| Item | `collector_group` | `&"player"` | Who collects it and who the magnet pulls toward. |
| Effects | `score_value` | `0` | `GameState.add_score` (0 = off). |
| Effects | `heal_amount` | `0` | `heal()` on the collector's `HealthComponent` (0 = off). |
| Effects | `restore_stat`, `restore_amount` | `&""`, `0` | `restore()` on the collector's `StatPoolComponent` with that stat. |
| Effects | `status_effect` | empty | Buff or debuff applied to the collector's `StatusEffectsComponent`. |
| Effects | `add_to_inventory` | `false` | `GameState.add_item(item_id, amount)`. |
| Magnet | `magnet_radius` | `0` | Own pull radius (0 = off). |
| Magnet | `accept_magnets` | `true` | Also pulled by `PickupMagnet` nodes. |
| Magnet | `magnet_acceleration`, `magnet_max_speed` | `2000`, `700` | Homing speed once attracted (it keeps homing until collected). |
| Idle | `visual` | auto | Node that bobs/spins/blinks/pops; first `Sprite2D`/`AnimatedSprite2D` child. |
| Idle | `bob_height`, `bob_speed`, `spin_speed` | `4` px, `1.2` /s, `0` °/s | 0 = off. Pickups start at random bob phases. |
| Collect Feel | `collect_effect`, `collect_time` | `POP`, `0.25` s | `POP` (grow + fade), `FLY_UP` (rise + fade), `NONE`. |
| Collect Feel | `wait_for_sound` | `true` | Keeps the hidden node alive until `sounds[&"collect"]` has finished, so the sound is not cut. |
| Collect Feel | `max_sound_wait` | `2.0` s | Upper limit for that wait; freeing the node then cuts the sound. Use one-shot (non-looping) collect sounds: a looping stream logs a warning and is cut here. |
| Lifetime | `despawn_time` | `0` | Seconds until it vanishes uncollected (0 = never); counts from landing for drops. |
| Lifetime | `blink_time`, `blink_speed` | `2` s, `8` | Blink before despawning (0 = no blink). |
| Lifetime | `respawn_time` | `0` | Comes back at its place after collect (0 = freed). |
| Drop | `drop_distance`, `drop_arc_height`, `drop_time` | `48` px, `24` px, `0.45` s | Throw of `spawn_drop()` / `launch()` (distance random 50–100 %, 0 arc = flat slide). |
| Drop | `pickup_delay` | `0.3` s | No collect or magnet right after landing. |

## Behaviour
- Collect: collision off, effects, signals, the collect animation/tween, then freed (or hidden until respawn).
- Magnet homing collects on arrival even while the collision shape slot is still empty.
- Drops fly with a fake arc (the visual is lifted, the area moves on the ground); they do not collide with walls in flight, so drop near open floor.
- Pause and hitstop freeze bobbing, magnet, timers, despawn and respawn.

## Code API
- `collect(collector)` (e.g. a chest handing out its contents), `launch(from_global, direction := Vector2.ZERO)`, `is_collectable`.
- `static spawn_drop(scene, at_global, parent, count := 1) -> Array[Pickup]`.
- Item tally in `GameState`: `add_item(id, amount)`, `get_item_count(id)`, `has_item(id, amount := 1)`, `spend_item(id, amount := 1) -> bool`, `items`; reset by restart (`game_started`).
- `is_gone()` (collected): called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `collected(collector, item_id, amount)`: connect custom pickup actions here.
- `action_triggered(action)` (a child `SoundComponent` plays the same names): `&"collect"`, `&"spawn"` (respawned / drop landed), `&"despawn"`.
- **SignalBus:** `item_collected(item_id, amount)` on every collect; `inventory_changed(item_id, count)` from `GameState` when the tally changes.

## Blueprint
`tests/pickup/PickupTest.tscn` (template only) with sample pickups in `tests/pickup/samples/` (coin, key, health potion, mana orb, gem drop). Keys: WASD move, 1 drop gems, 2 hurt, 3 spend mana, 4 toggle player magnet, 5 use a key, R reset. `Coin1.collected` is connected in the inspector.
