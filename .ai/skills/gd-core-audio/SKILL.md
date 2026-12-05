---
name: gd-core-audio
description: Reference for the pre-installed AudioManager and MusicManager autoloads and the bus layout. Read when a game plays music, non-positional SFX, or manipulates sound from code (tension, fear, underwater, slow motion).
---

# Core Audio (Pre-installed — Do Not Recreate)

## Bus Layout (`default_bus_layout.tres`)
| Bus | Sends to | Purpose | Effects (manipulation effects start disabled) |
|---|---|---|---|
| `Master` | — | Master slider | — |
| `Music` | Master | Music slider | Amplify, LowPassFilter, PitchShift |
| `SFX` | Master | SFX slider | Amplify, LowPassFilter, Reverb, PitchShift |
| `Dialog` | Master | Dialog slider (optional: `SettingsPanel.show_dialog_volume`) | Amplify |
| `Ambience` | SFX | `AmbienceZone` | Amplify, LowPassFilter |
| `Cave` / `Hall` | SFX | `AcousticZone` presets | Reverb (on) |
| `Muffled` | SFX | `AcousticZone` preset | LowPassFilter 700 Hz (on) |
| `SoundComponent_<id>` | zone bus or SFX | Created at runtime per `SoundComponent` (distance volume + filter) | LowPassFilter |

Never change bus volumes directly (the settings sliders own them); use `AudioManager.duck_bus()` for runtime volume changes.

## AudioManager (Autoload)
Non-positional one-shots:
- `register_sfx(name, stream)`, `register_sfx_library({name: stream})` (e.g., in `Main._ready()`)
- `SignalBus.sfx_requested.emit(name)` or `play_sfx_by_name(name, db, pitch)` / `play_sfx(stream, db, pitch, bus)` → voice id; `stop_sfx(id, bus)`

Sound manipulation (any bus, tweened, effect auto-enabled, missing effects auto-added):
- `tween_bus_effect(bus, &"AudioEffectXxx", &"property", value, duration) -> Tween`. This is the generic primitive.
- Wrappers: `duck_bus(bus, db, t)`, `set_bus_lowpass(bus, hz, t)`, `set_bus_reverb(bus, wet, t)`, `set_bus_pitch(bus, pitch, t)`
- `reset_bus(bus, t)`, `reset_all(t)`. Everything resets automatically on scene change.
- Pausing muffles the Music bus automatically.

Mood:
- `set_tension(0..1, duration)`: ducks and dulls `Ambience`, adds a reverb tail to `SFX`, emits `SignalBus.tension_changed(amount, duration)`. The preset values are `tension_*` vars on AudioManager.

## MusicManager (Autoload)
- `play(stream, fade, from_position)` crossfades (same track = no-op, `null` = stop); `stop(fade)`; `current_stream`
- `set_pitch(scale, t)`: speed + pitch (music accelerating). Pitch only: `AudioManager.set_bus_pitch(&"Music", ...)`.
- `AudioStreamSynchronized`: `set_layer_volume(layer, linear, t)`. With `tension_drives_layers` (default on), layer 0 is the base and layers 1..N-1 fade in progressively as tension rises.
- `AudioStreamInteractive`: `switch_clip(&"clip_name")` uses the resource's transitions.

## Live Example
`tests/audio/AudioTest.tscn` (+ `AudioTest.gd`) uses every audio brick and API above with hotkeys. Copy wiring from there.

## Tension Recipes
```gdscript
AudioManager.set_tension(0.6, 3.0)                       # world closes in, music layers join
MusicManager.set_pitch(1.08, 4.0)                        # music slowly speeds up
AudioManager.set_bus_pitch(&"SFX", 0.85, 2.0)            # everything sounds lower, wrong
AudioManager.tween_bus_effect(&"Music", &"AudioEffectDistortion", &"drive", 0.4, 2.0)
SignalBus.tension_changed.connect(func(t, _d): heartbeat.volume_db = lerpf(-40.0, 0.0, t))
AudioManager.set_tension(0.0, 5.0)                       # release
```
