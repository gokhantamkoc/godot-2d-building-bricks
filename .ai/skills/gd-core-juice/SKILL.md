---
name: gd-core-juice
description: Reference for the pre-installed JuiceManager autoload (trauma screen shake and hitstop freeze frames driven by SignalBus). Read whenever a game needs hit feedback, explosions, impacts, or camera shake.
---

# Juice Manager (Pre-installed — Do Not Recreate)

## Rule
Gameplay never shakes a camera or touches `Engine.time_scale` itself. It emits a `SignalBus` event and `JuiceManager` reacts:
```gdscript
SignalBus.camera_shake_requested.emit(0.6, 0.35)  # intensity 0..1, duration in seconds
SignalBus.hitstop_requested.emit(0.08)            # freeze the game for 80 ms (real time)
```
Direct calls do the same: `JuiceManager.shake(intensity, duration)`, `JuiceManager.hitstop(duration)`.

## JuiceManager (Autoload, `features/scripts/core/JuiceManager.gd`)
- **Shake** moves the **current** `Camera2D` (`get_viewport().get_camera_2d()`) through its `offset`, using smooth noise scaled by `trauma^shake_exponent`. No reference or wiring is needed: the camera under `Player` works as is.
  - Only the shake's own part of `offset` is added and removed, so offsets set by other code (look-ahead, cutscenes) are kept.
  - Requests combine: trauma takes the stronger intensity and lasts for the longer remaining time.
  - Runs on real time: keeps shaking during a hitstop, freezes while the game is paused.
  - `CanvasLayer` UI (HUD, overlays) never shakes.
- **Hitstop** sets `Engine.time_scale = hitstop_time_scale` for `duration` real-time seconds, then restores the previous scale. Physics, `_process` deltas, animations, tweens and timers freeze. Overlapping requests extend the freeze instead of stacking.
- `reset_all()` stops both at once and runs automatically on every scene change (restart, menu).
- Read-only state: `trauma` (0..1), `is_hitstopped`.

| Variable | Default | Purpose |
|---|---|---|
| `shake_enabled` | `true` | `false` ignores shake requests (e.g. a reduced-motion option). |
| `shake_max_offset` | `(24, 16)` px | Offset at full trauma. Scale with your resolution / pixel art zoom. |
| `shake_frequency` | `18.0` | Noise speed: higher = more jittery, lower = rolling sway. |
| `shake_exponent` | `2.0` | `offset = trauma^exponent`: small hits stay subtle, big ones punch. |
| `hitstop_time_scale` | `0.0` | `0` = full freeze; `0.05` = near-freeze (slow-motion feel). |
| `hitstop_max_duration` | `0.3` s | Safety cap per request. |

Tweak them from code, e.g. in `Main._ready()`: `JuiceManager.shake_max_offset = Vector2(8, 6)`.

## Suggested values per genre
| Event | Shake (intensity, duration) | Hitstop |
|---|---|---|
| Light hit / landing | `0.2–0.3, 0.2` | `0.03–0.05` |
| Player hurt | `0.5–0.6, 0.3` | `0.08` |
| Heavy hit / kill | `0.6–0.8, 0.4` | `0.1–0.15` |
| Explosion | `0.8–1.0, 0.5` | `0.05` |
| Earthquake / boss stomp | `0.3–0.5, 1.5–3.0` | — |

## Blueprint
`tests/juice/JuiceTest.tscn` (template only): keys 1–3 shake (light, heavy, long rumble), 4 hitstops, Space plays a typical hit (hitstop + shake). A `Sprite2D` moved in `_process(delta)` shows the freeze; the HUD on its `CanvasLayer` shows that UI does not shake.
