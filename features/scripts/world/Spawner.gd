class_name Spawner
extends Node2D
## Timed spawning: every `interval_min`..`interval_max` seconds one of `scenes` (weighted pick) is
## instanced at one of the spawn points. Points are the `spawn_points` list, else the Marker2D
## children, else this node. Connect `spawned` to set up each new node (lane, speed, target...).
## Runs on a child Timer, so pause and hitstop stop it.

signal spawned(node: Node, point: Node2D)

## Scenes to spawn; one is picked per tick.
@export var scenes: Array[PackedScene] = []
## Pick weight per scene, same order as `scenes`. Missing entries count as 1.
@export var weights: PackedFloat32Array = PackedFloat32Array()
## Where things appear. Empty = Marker2D children of this node; none = this node's position.
@export var spawn_points: Array[Node2D] = []
## Parent of spawned nodes. Empty = this node's parent (so they do not move with the spawner).
@export var spawn_parent: Node

@export_group("Timing")
@export var autostart: bool = true
## Random seconds between two spawns.
@export var interval_min: float = 1.0
@export var interval_max: float = 2.0
## Seconds before the first spawn (-1 = one normal interval).
@export var first_delay: float = -1.0

@export_group("Limits")
## Most spawned nodes alive at once (0 = no limit). Ticks at the limit are skipped.
@export var max_alive: int = 0
## Stop after this many spawns (0 = endless).
@export var max_total: int = 0
## Never use the same spawn point twice in a row (when there are two or more).
@export var avoid_same_point: bool = false

var spawn_count: int = 0
var alive: Array[Node] = []

var _timer: Timer
var _last_point: Node2D

func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_timeout)
	add_child(_timer)
	if autostart:
		start()

## Starts (or restarts) the spawn timer.
func start() -> void:
	_timer.start(first_delay if first_delay >= 0.0 and spawn_count == 0 else _next_interval())

func stop() -> void:
	_timer.stop()

func is_running() -> bool:
	return not _timer.is_stopped()

## Spawns one node right away (ignores the limits). `scene_index` / `point` -1 / null = random.
func spawn_now(scene_index: int = -1, point: Node2D = null) -> Node:
	if scenes.is_empty():
		return null
	var scene := scenes[scene_index if scene_index >= 0 else _pick_scene()]
	if scene == null:
		return null
	if point == null:
		point = _pick_point()
	var node := scene.instantiate()
	var parent := spawn_parent if spawn_parent else get_parent()
	parent.add_child(node)
	if node is Node2D:
		(node as Node2D).global_position = point.global_position if point else global_position
	spawn_count += 1
	_track(node)
	spawned.emit(node, point)
	return node

## All usable spawn points (the list, else Marker2D children).
func get_points() -> Array[Node2D]:
	if not spawn_points.is_empty():
		return spawn_points
	var markers: Array[Node2D] = []
	for child in get_children():
		if child is Marker2D:
			markers.append(child)
	return markers

func save_state() -> Dictionary:
	var paths := []
	for node in alive:
		paths.append(str(get_path_to(node)))
	return {"count": spawn_count, "running": is_running(), "time_left": _timer.time_left, "alive": paths}

func load_state(data: Dictionary) -> void:
	spawn_count = data.get("count", 0)
	_timer.stop()
	if data.get("running", false):
		_timer.start(maxf(data.get("time_left", 0.0), 0.05))
	_adopt.call_deferred(data.get("alive", []))  # once SaveManager has created them again

## Counts restored nodes as its own again, for max_alive. `spawned` is not emitted for them.
func _adopt(paths: Array) -> void:
	for path: String in paths:
		var node := get_node_or_null(path)
		if node and not node in alive:
			_track(node)

func _track(node: Node) -> void:
	alive.append(node)
	node.tree_exiting.connect(func() -> void: alive.erase(node))

func _on_timeout() -> void:
	if max_total > 0 and spawn_count >= max_total:
		return
	if max_alive <= 0 or alive.size() < max_alive:
		spawn_now()
	if max_total <= 0 or spawn_count < max_total:
		_timer.start(_next_interval())

func _next_interval() -> float:
	return maxf(0.05, randf_range(interval_min, maxf(interval_min, interval_max)))

func _pick_scene() -> int:
	var total := 0.0
	for i in scenes.size():
		total += _weight(i)
	var roll := randf() * total
	for i in scenes.size():
		roll -= _weight(i)
		if roll <= 0.0:
			return i
	return scenes.size() - 1

func _weight(i: int) -> float:
	return maxf(0.0, weights[i]) if i < weights.size() else 1.0

func _pick_point() -> Node2D:
	var points := get_points()
	if points.is_empty():
		return null
	if avoid_same_point and points.size() > 1 and _last_point in points:
		points = points.duplicate()
		points.erase(_last_point)
	_last_point = points.pick_random()
	return _last_point
