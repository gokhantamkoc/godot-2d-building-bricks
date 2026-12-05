---
name: gd-audio-acoustic-zone
description: Area2D that makes a region sound like a space (cave echo, hall reverb, muffled/underwater). Invoke for caves, dungeons, halls, water, or rooms behind walls.
---

# Acoustic Zone Brick

## Setup Instructions
1. Add an `Area2D` with `AcousticZone` (`res://features/scripts/audio/AcousticZone.gd`) to the level, plus a `CollisionShape2D` child (leave `shape = null` for the developer).
2. Pick `preset`:
   - `CAVE` → `Cave` bus (long, strong reverb)
   - `HALL` → `Hall` bus (medium reverb)
   - `MUFFLED` → `Muffled` bus (low-pass: underwater, behind walls)
   - `CUSTOM` → `custom_bus` (a bus the developer adds to `default_bus_layout.tres`)

## Behaviour
- Uses the built-in Area2D audio bus override: every `AudioStreamPlayer2D` (from `SoundComponent`, `AmbienceZone` spot sounds, ...) playing inside the area is routed to the preset bus. Those buses send to `SFX`.
- Routing depends on where the sound is emitted, not where the listener stands.
- `SoundComponent` routes itself into the zone bus after its distance filter (its `zone_mask` must include the zone's `collision_layer`; both default to layer 1). Plain `AudioStreamPlayer2D`s (e.g. `AmbienceZone` spot sounds) use the built-in override via their `area_mask`.

## Code API
- `set_effect_amount(amount 0..1, duration)`: reverb wet for CAVE/HALL, dullness for MUFFLED. Zones sharing a preset share its bus.
- `get_zone_bus() -> StringName`
- For anything else use `AudioManager.tween_bus_effect(zone.get_zone_bus(), ...)` (see `gd-core-audio`).
