---
name: gd-audio-music-zone
description: Area2D that switches the music while the player is inside (cave theme, boss arena, village, safe room) and restores it on exit. Invoke when regions of a level need their own music.
---

# Music Zone Brick

## Setup Instructions
1. Add an `Area2D` with `MusicZone` (`res://features/scripts/audio/MusicZone.gd`) plus a `CollisionShape2D` child (leave `shape = null`).
2. Leave `music` empty for the developer; list it in `ACTIVE_FEATURES.md`.
3. The listener body must be in the group `listener_group` (default `player`).

## Behaviour
- Entering crossfades to `music` via `MusicManager.play()` over `fade_time`.
- Leaving returns to the previous track when `restore_on_exit` is on (silence if nothing played before).
- `music` may be any AudioStream, including `AudioStreamInteractive` and `AudioStreamSynchronized` (see `gd-core-audio`).
