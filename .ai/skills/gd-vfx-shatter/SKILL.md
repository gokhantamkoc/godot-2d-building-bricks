---
name: gd-vfx-shatter
description: Splits a Sprite2D, AnimatedSprite2D frame, or TileMapLayer tile into 2..N random polygon pieces that fly apart (no particles, no pre-cut art). Invoke for mining rocks/ore veins, breaking walls or crates, cracking ice or glass.
---

# Shatter Brick

## Setup Instructions
1. Add a `Node2D` with `ShatterComponent` (`res://features/scripts/vfx/ShatterComponent.gd`) to the breakable entity:
   - **Sprite2D / AnimatedSprite2D:** make it a child of the sprite, or a sibling of the sprite inside the entity. `target` is found automatically, or set it explicitly.
     ```
     Rock (StaticBody2D)
       Sprite2D              <- art slot stays empty for the developer
       CollisionShape2D
       ShatterComponent      free_after_shatter = Rock
     ```
   - **TileMapLayer:** one component under the layer handles every cell (`target` stays empty).
2. Call it from gameplay code (mining, damage, `HealthComponent` death...), passing the global hit position:
   - `shatter.shatter(hit_global_pos)` for the target sprite (it is hidden afterwards).
   - `shatter.shatter_tile(layer, cell, hit_global_pos)` for a tile (the cell is erased; pass `erase = false` to keep it).
3. Configure the `@export`s for the genre:
   - **Top-down mining (rubble stays):** `gravity = 0`, `damping = 4`, `lifetime = 0`
   - **Side view / platformer:** `gravity = 900`, `upward_boost = 300`, `damping = 0.5`, `lifetime = 1.5`
   - **Wall hit by a projectile / cracked ice:** `impact_focus = 0.8` (small chips at the hit point, big chunks further away), `min_pieces = 6`

## Exports
- `target`, `hide_target` (default true), `free_after_shatter` (e.g. the whole entity with its collision), `pieces_parent` (default: parent of `free_after_shatter`, else the target's parent / the layer).
- **Pieces:** `min_pieces = 2`, `max_pieces = 10` (random count per shatter), `impact_focus` 0..1.
- **Motion:** `burst_speed`, `upward_boost`, `gravity`, `damping`, `spin`, `lifetime` (0 = pieces stay; they stop processing once at rest), `fade_time`.

## Behaviour
- Voronoi split of the art's rectangle: exactly N convex `Polygon2D` pieces, each UV-mapped to its slice of the original texture. Respects sprite region, `hframes`/`vframes`/`frame`, flip, `AtlasTexture`, node rotation/scale, `texture_filter`, `z_index`. For tiles: atlas source tiles, `texture_origin`, alternative flip_h/flip_v (transpose is ignored; scene-collection tiles are skipped).
- Pieces are moved by code in their own `Shards` node (no physics bodies, no collisions with the world), so the entity can be freed immediately.
- Empty art slots are tolerated: no texture means nothing happens and an empty array is returned.
- `ShatterComponent.voronoi_split(rect, count, focus, focus_strength, rng)` is static and usable on its own.

## Emitted Signals
- `shattered(pieces: Array[Polygon2D])`: after spawning (add your own tweens, shaders, or collisions).
- `action_triggered(action: StringName)`: emits `&"shatter"`; a sibling `SoundComponent` plays `sounds[&"shatter"]`. If the entity is freed via `free_after_shatter`, its sound is cut. Emit `SignalBus.sfx_requested` or put the sound on a surviving node instead.

## Test / Blueprint
`tests/shatter/ShatterTest.tscn`: click art to split it, R = reset. Shows a top-down Rock, a side-view Ore (rotated and scaled), a Wall entity freed on shatter, and TileMapLayer cells.
With particles (dust, sparks, explosion, ember trails per piece): `tests/integration/shatter_particle/ShatterParticleTest.tscn` (see `gd-vfx-particles`).
