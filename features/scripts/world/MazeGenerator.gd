class_name MazeGenerator
extends Node

signal maze_generated(start_world_pos: Vector2, exit_world_pos: Vector2)

@export var target_tilemap: TileMapLayer
@export var maze_width: int = 21  # Must be odd for clean walls
@export var maze_height: int = 21 # Must be odd for clean walls
@export var tile_size: int = 32
@export var seed_value: int = 0   # 0 = random seed every run

@export_group("TileSet Coordinates")
@export var source_id: int = 0
@export var floor_atlas_coords: Vector2i = Vector2i(0, 0)
@export var wall_atlas_coords: Vector2i = Vector2i(1, 0)

var _grid: Array[Array] = []
var _rng := RandomNumberGenerator.new()
var _used_seed: int = 0
var _loaded_seed: int = 0  # from a save: the next maze is built with it

func _ready() -> void:
	# Defer generation one frame so Main.tscn signals are connected first
	call_deferred("generate_maze")

func generate_maze() -> void:
	if _loaded_seed != 0:
		_rng.seed = _loaded_seed
		_loaded_seed = 0
	elif seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_used_seed = _rng.seed

	# Force odd dimensions so outer borders are always solid walls
	var w := maze_width if maze_width % 2 == 1 else maze_width + 1
	var h := maze_height if maze_height % 2 == 1 else maze_height + 1

	_init_solid_grid(w, h)
	_carve_passages(Vector2i(1, 1), w, h)
	_paint_tilemap(w, h)

	var start_cell := Vector2i(1, 1)
	var exit_cell := Vector2i(w - 2, h - 2)

	maze_generated.emit(
		_cell_to_world(start_cell),
		_cell_to_world(exit_cell)
	)

## The same maze again: load_state() takes effect with the next generate_maze(), and a Saveable loads
## it before the first one.
func save_state() -> Dictionary:
	return {"seed": _used_seed, "width": maze_width, "height": maze_height}

func load_state(data: Dictionary) -> void:
	_loaded_seed = data.get("seed", 0)
	maze_width = data.get("width", maze_width)
	maze_height = data.get("height", maze_height)

func _init_solid_grid(w: int, h: int) -> void:
	_grid.clear()
	for y in range(h):
		var row: Array[int] = []
		row.resize(w)
		row.fill(1) # 1 = Wall, 0 = Floor
		_grid.append(row)

func _carve_passages(start: Vector2i, w: int, h: int) -> void:
	var stack: Array[Vector2i] = [start]
	_grid[start.y][start.x] = 0

	var directions: Array[Vector2i] = [
		Vector2i(0, -2), Vector2i(0, 2),
		Vector2i(-2, 0), Vector2i(2, 0)
	]

	while not stack.is_empty():
		var current: Vector2i = stack.back()
		var neighbors: Array[Vector2i] = []

		for dir in directions:
			var next := current + dir
			if next.x > 0 and next.x < w - 1 and next.y > 0 and next.y < h - 1:
				if _grid[next.y][next.x] == 1:
					neighbors.append(next)

		if not neighbors.is_empty():
			var chosen: Vector2i = neighbors[_rng.randi() % neighbors.size()]
			var wall_between := current + ((chosen - current) / 2)
			_grid[wall_between.y][wall_between.x] = 0
			_grid[chosen.y][chosen.x] = 0
			stack.append(chosen)
		else:
			stack.pop_back()

func _paint_tilemap(w: int, h: int) -> void:
	if not target_tilemap:
		push_warning("MazeGenerator: No target_tilemap assigned.")
		return

	target_tilemap.clear()

	# Safely skip tile painting until you assign your TileSet resource in the editor
	if not target_tilemap.tile_set:
		return

	for y in range(h):
		for x in range(w):
			var coords := floor_atlas_coords if _grid[y][x] == 0 else wall_atlas_coords
			target_tilemap.set_cell(Vector2i(x, y), source_id, coords)

func _cell_to_world(cell: Vector2i) -> Vector2:
	var local_pos := Vector2(cell.x * tile_size + tile_size * 0.5, cell.y * tile_size + tile_size * 0.5)
	if target_tilemap:
		return target_tilemap.to_global(local_pos)
	return local_pos
