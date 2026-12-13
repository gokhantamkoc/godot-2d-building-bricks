---
name: gd-world-maze-generator
description: Generates a procedural grid maze onto a TileMapLayer and emits start/exit positions. Invoke for Maze Runners, dungeon crawlers, or labyrinth games.
---

# Procedural Maze Generator Brick

## Setup Instructions
1. Add a `TileMapLayer` node to `Main.tscn` (leave `tile_set = null` for developer art pass).
2. Add `MazeGenerator` (`res://features/scripts/world/MazeGenerator.gd`) as a child of `Main`.
3. Assign the `TileMapLayer` to `MazeGenerator.target_tilemap`.
4. Connect `MazeGenerator.maze_generated(start_pos: Vector2, exit_pos: Vector2)` to position the `Player` and spawn an exit trigger (`Area2D`).

## TileSet Mapping (For Developer Art Pass)
- `floor_atlas_coords` (Default `Vector2i(0, 0)`): Walkable path tiles.
- `wall_atlas_coords` (Default `Vector2i(1, 0)`): Solid wall tiles (ensure physics collision layer is painted on this tile in the `TileSet`).

## Saving
A `Saveable` directly under the `MazeGenerator` (`gd-core-save`) keeps its size and seed, so loading builds the same maze again, also with `seed_value = 0`.
