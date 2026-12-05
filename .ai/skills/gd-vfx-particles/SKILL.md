---
name: gd-vfx-particles
description: One-click GPUParticles2D presets (rain, snow, waterfall, leaves, tornado, fireflies, fire, neon, magic, trail, explosion, sparks, dust, smoke) with quick knobs and signal wiring. Invoke for weather, ambient life, light/glow effects, trails, and hit/break/explosion bursts.
---

# Generic Particles 2D Brick

## What Particles 2D Can Do (and the preset for it)
| Use | Preset | Notes |
|---|---|---|
| Weather | `RAIN`, `SNOW` | Node at the top of the view; `area_size` = width x fall height; `wind` drifts/slants it. Hail, sandstorm, ash: start from one and tint/size it. |
| Waterfall | `WATERFALL` | `area_size` = ledge width x drop height. Add `SMOKE` tinted white at the base for mist. |
| Flying leaves | `LEAVES` | Tumble, flutter and sway; give it a leaf texture. Petals, paper, feathers alike. |
| Tornado | `TORNADO` | Spinning funnel from a custom particle shader; `wind` leans it; it moves with the node. Whirlwinds, dust devils. |
| Illumination | `FIREFLIES`, `FIRE` | Additive light motes / flames. Torches, campfires, candles, glowing spores. |
| Neon | `NEON` | Glowing ring, or any outline via `emission_shape_node` (Line2D / Path2D / Polygon2D). Signs, electric fences, glowing edges. |
| Magic | `MAGIC` | Swirling, twinkling sparkles on a ring: auras, portals, spell circles, pickups. |
| Trails | `TRAIL` | Particles stay where the moving node left them: comets, dashes, projectiles, debris. |
| Explosion / impacts | `EXPLOSION`, `SPARKS`, `DUST` | One-shot: call `burst()`. Mining, hits, landings, breaking. |
| Smoke / steam | `SMOKE` | Chimneys, aftermath, steam (tint white). |

## Setup Instructions
1. Add a `GPUParticles2D` with `GenericParticles2D` (`res://features/scripts/vfx/GenericParticles2D.gd`) where the effect lives (a world spot, or a child of the entity it follows). Pick `preset`; it previews live in the editor.
2. Adapt it with the quick knobs (all regenerate the material):
   - `area_size` (px, 0 on an axis = preset default), `emission_shape_node`
   - `particle_size` (px, 0 = default; independent of the texture size), `tint`, `glow`
   - `density` (amount multiplier; tween the native `amount_ratio` for smooth changes), `wind`
3. Art slot: `texture` stays empty for the developer (particles draw as small squares until then). Soft round textures suit glow, fire, smoke, dust, magic; leave rain, sparks, snow plain or use a streak/flake.
4. More control: set `preset = CUSTOM`. The generated material stays and is edited natively (CUSTOM never touches it).
5. Glow / neon bloom: enable `rendering/viewport/hdr_2d` (or `get_viewport().use_hdr_2d = true`) and add a `WorldEnvironment` with `background_mode = Canvas` and `glow_enabled`. Then `glow > 0` makes colours exceed 1.0 and bloom. Without it, glow only brightens.

## Triggering
- **One-shots** (`EXPLOSION`, `SPARKS`, `DUST`) never fire on their own: `particles.burst(global_pos)` spawns an independent copy (in `burst_parent`, default the current scene) that plays once and frees itself. Bursts overlap, and survive the emitter's entity being freed. Works with any preset (a continuous one emits one cycle).
- **By signal name**, like `SoundComponent`: the sibling / parent signals drive it.
  - `burst_actions = [&"shatter"]`: `action_triggered(&"shatter")` calls `burst()` at the emitter.
  - `emit_states = [&"dash"]`: emits only while `state_changed` reports one of these states (dash trail, walk dust).
- **Continuous** presets emit from the start (pre-warmed, so weather is already falling). Toggle the native `emitting`.
- Runtime changes: set any knob or `preset` from code (applied next frame) or call `apply()` right away (also after moving `emission_shape_node` or changing `texture` in code).

## Per Genre
- **Top-down:** `DUST` / `SPARKS` bursts on hits; `LEAVES` / `SNOW` with a small `area_size.y` per screen; `FIREFLIES` in dark areas.
- **Side view / platformer:** `RAIN` at the camera top (child of `Camera2D`), `TRAIL` with `emit_states = [&"dash"]` under `Player`, `DUST` with `burst_actions = [&"land"]`.
- **Breakables:** see the integration test below (`ShatterComponent` + particles).

## Emitted Signals
None of its own; it uses the native `finished` of `GPUParticles2D`. Burst copies free themselves on `finished`.

## Test / Blueprint
- `tests/particles/ParticlesTest.tscn`: playground. ←/→ presets, click = burst, right drag = move, A/D wind, W/S density, G glow, C tint, T texture, N emit along a star `Line2D`. Select `Playground` in the editor to experiment in the inspector.
- `tests/integration/shatter_particle/ShatterParticleTest.tscn`: with `ShatterComponent`: dust wired by action name, sparks at the hit point from code, an explosion that outlives the freed entity, ember trails on every piece (`shattered` signal), an aura that disappears with the art.
