class_name TopDownMover
extends Node

signal state_changed(new_state: StringName)
signal facing_changed(dir: Vector2)
signal action_triggered(action: StringName)

@export_group("Movement")
@export var move_speed: float = 200.0
@export var four_way_only: bool = true
@export var snap_to_grid: bool = false
@export var grid_size: int = 32

@export_group("Dash")
@export var enable_dash: bool = true
@export var dash_speed: float = 480.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.8

var _body: CharacterBody2D
var _current_state: StringName = &""
var _facing: Vector2 = Vector2.DOWN
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _grid_target: Vector2
var _is_moving_grid: bool = false

func _ready() -> void:
	# Supports being attached either directly to CharacterBody2D or under Player/Components
	_body = get_parent() as CharacterBody2D
	if not _body and get_parent():
		_body = get_parent().get_parent() as CharacterBody2D
	assert(_body != null, "TopDownMover must be a child of CharacterBody2D or Player/Components")
	_grid_target = _body.global_position
	_set_state(&"idle")

# Paused by a StateMachine or by death: the rest of the dash is lost, not continued later.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED and _is_dashing:
		_end_dash()

func _physics_process(delta: float) -> void:
	_update_timers(delta)

	if _is_dashing:
		_body.velocity = _facing * dash_speed
		_body.move_and_slide()
		return

	var input_dir := _get_input_direction()

	if enable_dash and Input.is_action_just_pressed("action_primary") and _cooldown_timer <= 0.0 and input_dir != Vector2.ZERO:
		_start_dash(input_dir)
		return

	if snap_to_grid:
		_process_grid_movement(input_dir, delta)
	else:
		_process_free_movement(input_dir)

func _process_free_movement(input_dir: Vector2) -> void:
	if input_dir != Vector2.ZERO:
		_update_facing(input_dir)
		_set_state(&"walk")
		_body.velocity = input_dir * move_speed
	else:
		_set_state(&"idle")
		_body.velocity = Vector2.ZERO

	_body.move_and_slide()

func _process_grid_movement(input_dir: Vector2, delta: float) -> void:
	if not _is_moving_grid:
		if input_dir != Vector2.ZERO:
			_update_facing(input_dir)
			var next_pos := _body.global_position + (input_dir * grid_size)
			if not _body.test_move(_body.global_transform, input_dir * grid_size):
				_grid_target = next_pos
				_is_moving_grid = true
				_set_state(&"walk")
		else:
			_set_state(&"idle")
	else:
		_body.global_position = _body.global_position.move_toward(_grid_target, move_speed * delta)
		if _body.global_position.distance_to(_grid_target) < 0.5:
			_body.global_position = _grid_target
			_is_moving_grid = false

## Saved between two grid cells: the cell it is heading for, so it never ends up off the grid.
func get_save_position() -> Vector2:
	return _grid_target if _is_moving_grid else _body.global_position

func _start_dash(dir: Vector2) -> void:
	_update_facing(dir)
	_is_dashing = true
	_is_moving_grid = false
	_dash_timer = dash_duration
	_cooldown_timer = dash_cooldown
	_set_state(&"dash")
	action_triggered.emit(&"dash_start")

func _update_timers(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _is_dashing:
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			_end_dash()

func _end_dash() -> void:
	_is_dashing = false
	_grid_target = _body.global_position.snapped(Vector2(grid_size, grid_size))
	action_triggered.emit(&"dash_end")

func _get_input_direction() -> Vector2:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if four_way_only and dir != Vector2.ZERO:
		if abs(dir.x) > abs(dir.y):
			dir = Vector2(sign(dir.x), 0)
		else:
			dir = Vector2(0, sign(dir.y))
	return dir

func _update_facing(dir: Vector2) -> void:
	if dir != _facing:
		_facing = dir
		facing_changed.emit(_facing)

func _set_state(new_state: StringName) -> void:
	if _current_state != new_state:
		_current_state = new_state
		state_changed.emit(_current_state)
