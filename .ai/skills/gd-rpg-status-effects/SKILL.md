---
name: gd-rpg-status-effects
description: Timed or permanent buffs and debuffs (StatusEffect resources) for any actor - player, enemy, boss, NPC - run by StatusEffectsComponent and shown in the HUD. Currently provides invulnerability - shields, star power, dodge and respawn protection, protection after every hit or every N hits (bosses). Invoke when an actor needs invulnerability or a buff.
---

# Status Effects Brick

`HealthComponent` counts every hit. Invulnerability is always a buff from this brick. Damage or healing over time and stat or speed modifiers are planned for the same resource and do not exist yet.

## Setup Instructions
1. Add a `Node` with `StatusEffectsComponent` (`res://features/scripts/rpg/StatusEffectsComponent.gd`) next to the actor's `HealthComponent` (normally under `Components`).
2. Create one `StatusEffect` resource per buff (right click in the FileSystem dock > New Resource > `StatusEffect`), or make it inline in the slot. Give it a unique `id`. One `.tres` can be shared by any number of actors.
3. Give it to an actor in one of three ways:
   - **From the start:** add it to `starting_effects`.
   - **Pickup:** put it in the `status_effect` slot of a `Pickup` (`gd-world-pickup`).
   - **Code (spell, dodge, respawn, checkpoint):** `StatusEffectsComponent.find_on(body).apply(SHIELD)`. `find_on` returns null for a body without the component.
4. Presets:
   - **Player protection after a hit (platformer, top-down):** in `starting_effects`, `invulnerability = AFTER_HITS`, `hits_to_trigger = 1`, `trigger_seconds = 0.8`, `show_in_hud = false`. Recommended for any player that can touch enemies or face bullet volleys.
   - **Boss:** the same with `hits_to_trigger = 3`, `trigger_seconds = 2`.
   - **Common enemy:** no component, so rapid fire and shotgun pellets all count.
   - **Shield / star power-up:** `invulnerability = WHILE_ACTIVE`, `duration = 5`, with `display_name` and `icon`.
   - **Dodge roll / respawn:** `WHILE_ACTIVE`, `duration = 0.3` / `2`, `show_in_hud = false`, applied from code.
   - **Invincible NPC:** `WHILE_ACTIVE`, `duration = 0` in `starting_effects`.

## StatusEffect exports
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `id` | `&""` | Unique name, required. |
| | `display_name`, `icon`, `is_debuff` | empty, empty, `false` | What the HUD shows. `icon` stays empty for the art pass. |
| | `duration` | `0` s | 0 = permanent (until removed or the actor dies). |
| | `max_stacks` | `1` | Applying it again adds a stack up to this. Stacks are counted and shown; invulnerability does not get stronger with them. |
| | `show_in_hud` | `true` | Off for built-in traits. |
| Invulnerability | `invulnerability` | `NONE` | `WHILE_ACTIVE` = no damage while the effect lasts. `AFTER_HITS` = takes hits, then is protected for a moment. |
| Invulnerability | `hits_to_trigger` | `1` | `AFTER_HITS`: hits taken before the protection starts. The count restarts after it. |
| Invulnerability | `trigger_seconds` | `0.8` s | `AFTER_HITS`: length of the protection. |

## StatusEffectsComponent exports
`starting_effects: Array[StatusEffect]` (empty), `player_group = &"player"` (an actor in this group emits the SignalBus events).

## Behaviour
- Applying an active effect again adds a stack and keeps the longer of the two times; a permanent effect stays permanent.
- Several invulnerability effects can overlap; the actor is vulnerable once none protects it.
- Protection starts inside the hit that triggers it, so later hits in the same frame are already blocked.
- Death ends all effects, and a dead actor accepts none. `HealthComponent.kill()` ignores invulnerability.
- Pause and hitstop stop the timers.

## Code API
- `static find_on(body) -> StatusEffectsComponent`.
- `apply(effect, duration := -1)`: `duration` overrides the effect's own (0 = permanent). `remove(id)`, `clear()`.
- `has_effect(id)`, `get_time_left(id)` (0 = permanent or not active), `get_stacks(id)`, `is_invulnerable()`.
- `save_state()` / `load_state(data)`: called by a `Saveable` on the object (`gd-core-save`).

## Emitted Signals
- `effect_applied(effect, stacks)` (also on refresh), `effect_removed(effect)`.
- `invulnerability_changed(invulnerable)`: blink the sprite or show a shield here.
- **SignalBus (player only, `show_in_hud`):** `status_applied(...)`, `status_removed(id)` (the `HudStatusRow`s in `AdvancedHud` listen).

## Blueprint
`tests/status_effects/StatusEffectsTest.tscn` (template only), effects in `samples/`: player protected after each hit, a boss after every third, an invincible NPC, a grunt without buffs, a shield potion and a shield spell.
