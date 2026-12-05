---
name: gd-audio-ambience-zone
description: Area2D that plays the background sound of a place (wilderness crickets/birds, cave drips, city hum, wind) with random positional spot sounds and crossfades between zones. Invoke for any explorable environment.
---

# Ambience Zone Brick

## Setup Instructions
1. Add an `Area2D` with `AmbienceZone` (`res://features/scripts/audio/AmbienceZone.gd`) per environment region, plus a `CollisionShape2D` child (leave `shape = null`).
2. Leave `bed` and `spot_sounds` empty for the developer; list them in `ACTIVE_FEATURES.md` (e.g., "Forest bed: looping crickets/wind", "Forest spots: AudioStreamRandomizer of bird chirps").
3. The listener body must be in the group `listener_group` (default `player`; the standard Player scene already is).
4. Overlapping zones: set the Area2D `priority` (higher wins; ties go to the last entered).

## Behaviour
- Entering fades in the looping `bed` (non-positional) over `fade_time`; leaving fades it out. Moving between zones crossfades.
- While active, plays `spot_sounds` every `spot_interval_min..max` seconds at a random point inside the zone's shape (positional, `spot_max_distance`).
- Plays on the `Ambience` bus (→ `SFX`), which `AudioManager.set_tension()` ducks and dulls.

## Code API
- `is_active() -> bool`
- Tweak the bus from code with `AudioManager.duck_bus(&"Ambience", db, t)` / `set_bus_lowpass(&"Ambience", hz, t)`.
