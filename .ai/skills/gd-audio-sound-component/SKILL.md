---
name: gd-audio-sound-component
description: Positional, polyphonic sounds for any entity (player, enemy, NPC, animal, prop) driven by the same state/action signals as animations. Invoke whenever an entity should make sounds.
---

# Sound Component Brick

## Setup Instructions
1. Add `SoundComponent` (`res://features/scripts/audio/SoundComponent.gd`) as a child of the entity's `Components` node (or directly under any `Node2D` entity).
2. Leave `sounds` empty for the developer's audio pass, but list the expected keys in `ACTIVE_FEATURES.md`: one per state (`idle`, `walk`, `dash`, ...) and per action (`dash_start`, `attack`, `roar`, ...) the entity's bricks emit.
3. Set `hearing_range` by how far the sound should carry:
   - `NEAR` (full volume to 60 px, silent at 800 px): footsteps, small props
   - `LOCAL` (150 px / 2000 px): crickets, doors, enemy grunts
   - `FAR` (400 px / 6000 px): bear roar, explosion, bell over a big open area. Measured: −4 dB at 830 px, −16 dB at 2200 px, −26 dB at 3000 px.
   - `CUSTOM`: `custom_reference_distance` / `custom_max_distance` (`custom_attenuation` only without realistic distance)
4. `bus` defaults to `SFX`; use `Dialog` for voices.

## Behaviour
- Auto-connects to the signals of its siblings and of its parent (a scripted entity such as a `Pickup`): `state_changed(state)` plays `sounds[state]` until the next state change (a looping stream, or repeated via `repeat_intervals`; see Footsteps below); `action_triggered(action)` plays `sounds[action]` once.
- Polyphonic: sounds overlap (`max_voices`). Use `AudioStreamRandomizer` streams for variation.
- Creates an `AudioStreamPlayer2D` child on the entity at runtime, so sounds follow it.

## Distance (`realistic_distance`, on by default)
- Loudness follows the real-world inverse-distance law: full volume within the reference distance, then −6 dB per doubling of distance; Godot's own curve (attenuation 1.0) only adds the final fade to silence at `max_distance`. Godot's default 2D curve alone stays almost flat near the source, so sounds seem close everywhere.
- Far sounds get duller as well as quieter (air absorption): a low-pass filter closes from 20 kHz (at the listener) to `far_cutoff_hz` (at `max_distance`).
- Each component gets a private bus `SoundComponent_<id>` (distance volume + filter) that sends to the `AcousticZone` bus the sound is emitted in, or to `bus` in open air. A distant cave bear is therefore muffled **and** echoing. The bus is removed when the component is freed.
- `zone_mask` = physics layers of the AcousticZones it reacts to (default layer 1).
- With `realistic_distance` off, only Godot's built-in 2D falloff (attenuation 2.0) and Area2D bus override are used (no private bus).

## Footsteps From Single-Step Samples
Most step samples are one hit. Put the sample (ideally inside an `AudioStreamRandomizer` with `random_pitch ≈ 1.08`, `random_volume_offset_db ≈ 2`) in `sounds[&"walk"]` and set `repeat_intervals = {&"walk": 0.45}` (≈ walking; 0.3 ≈ running). The step re-plays while the state lasts; each repeat replaces the previous hit (voices never pile up), and after the state ends the last hit may finish for at most one interval, so even a looping stream cannot get stuck. Do **not** use `AudioStreamPlaylist` with bpm/beat_count import settings for this: Godot's Ogg decoder leaves an audible tone in the gaps. Working example: `tests/audio/AudioTest.tscn`.

## Code API
- `play(name, volume_db := 0.0, pitch := 1.0) -> int` (voice id), `play_stream(stream, ...)`
- `stop(voice_id)`, `stop_all()`, `is_voice_playing(voice_id)`
- `set_voice_pitch(voice_id, pitch)`, `set_voice_volume(voice_id, db)`
- `player` (the `AudioStreamPlayer2D`): tween `pitch_scale` / `volume_db` to affect all voices.
- `apply_hearing_range()` after changing `hearing_range` from code.
- `get_output_bus()`: the bus the sound currently goes to (zone bus or `bus`).
