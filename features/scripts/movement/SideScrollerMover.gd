class_name SideScrollerMover
extends Node
## Side-view movement for platformers and endless runners: run, gravity, variable jump with coyote time
## and jump buffering. Optional: air jumps, dash, wall slide + wall jump, one-way drop, ladders, auto-run.
##
## The jump is tuned by height and time; gravity and jump speed are calculated from them.
## Moves the body with move_and_slide(), so is_on_floor() is valid for everyone (CameraFollow reads it).
## Ladders are Area2D nodes in the group `ladder_group`; they need no script.

## &"idle", &"run", &"jump", &"fall", &"dash", &"wall_slide", &"climb", &"climb_idle"
signal state_changed(new_state: StringName)
## Vector2.LEFT / Vector2.RIGHT
signal facing_changed(dir: Vector2)
## &"jump", &"air_jump", &"wall_jump", &"land", &"drop", &"dash_start", &"dash_end"
signal action_triggered(action: StringName)

## How far (px) the body is shifted down to get through a one-way platform.
const DROP_DISTANCE := 4.0
## How close (px) a wall must be to slide on it or jump off it.
const WALL_REACH := 3.0
## Up / down count as held beyond this stick value (one-way drop, grabbing a ladder).
const VERTICAL_THRESHOLD := 0.5
## Seconds before a ladder can be grabbed again after letting go.
const LADDER_REGRAB_DELAY := 0.25
const MIN_RUN_SPEED := 5.0

@export_group("Run")
## Top speed in px/s.
@export var run_speed: float = 240.0
## px/s² while a direction is held.
@export var acceleration: float = 1800.0
## px/s² while no direction is held.
@export var friction: float = 2400.0
## Share of acceleration and friction that works in the air. 1 = same as on the ground.
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.7

@export_group("Jump")
## Height in px of a full jump (button held).
@export var jump_height: float = 96.0
## Seconds from take-off to the highest point.
@export_range(0.05, 3.0, 0.01) var time_to_peak: float = 0.38
## Seconds to fall `jump_height` back down. Shorter than `time_to_peak` = snappier.
@export_range(0.05, 3.0, 0.01) var time_to_fall: float = 0.3
## Share of the upward speed lost when the button is released early. 0 = every jump is full height.
@export_range(0.0, 1.0, 0.05) var jump_cut: float = 0.6
## Top falling speed in px/s.
@export var max_fall_speed: float = 720.0
## Seconds after leaving a ledge (or a wall) in which a jump still works.
@export_range(0.0, 0.5, 0.01) var coyote_time: float = 0.1
## A jump pressed this many seconds too early is done on landing.
@export_range(0.0, 0.5, 0.01) var jump_buffer_time: float = 0.12
## Extra jumps in the air. 0 = off, 1 = double jump.
@export_range(0, 5) var air_jumps: int = 0

@export_group("Dash")
@export var enable_dash: bool = false
@export var dash_speed: float = 600.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.5
## Dashes per airtime. 0 = only on the ground.
@export_range(0, 5) var air_dashes: int = 1

@export_group("Walls")
## Slide down walls (while pressing toward them) and jump off them.
@export var enable_wall_moves: bool = false
@export var wall_slide_speed: float = 80.0
## Horizontal speed of a wall jump, away from the wall.
@export var wall_jump_push: float = 300.0
## Seconds after a wall jump in which left / right is ignored, so the push is not cancelled.
@export_range(0.0, 1.0, 0.01) var wall_jump_lock: float = 0.15

@export_group("One-Way Platforms & Ladders")
## Down + jump falls through a one-way platform.
@export var enable_drop_through: bool = true
## Up / down climbs inside Area2D nodes of the group `ladder_group`.
@export var enable_ladders: bool = true
@export var climb_speed: float = 140.0
@export var ladder_group: StringName = &"ladder"
## Physics layers searched for ladder areas.
@export_flags_2d_physics var ladder_mask: int = 0xFFFFFFFF

@export_group("Auto-Run")
## Endless runner: runs on its own, starting at `run_speed`. Left / right input is ignored.
@export var auto_run: bool = false
@export_enum("Right:1", "Left:-1") var auto_run_direction: int = 1
## Speed gained per second (px/s²). 0 = constant speed.
@export var auto_run_ramp: float = 4.0
@export var auto_run_max_speed: float = 480.0

@export_group("Input")
## Off = ignores input (cutscenes). jump(), dash() and auto-run keep working.
@export var input_enabled: bool = true
@export var left_action: StringName = &"move_left"
@export var right_action: StringName = &"move_right"
@export var up_action: StringName = &"move_up"
@export var down_action: StringName = &"move_down"
@export var jump_action: StringName = &"action_primary"
@export var dash_action: StringName = &"action_secondary"

## Current auto-run speed. Set it to `run_speed` to start the ramp again (e.g. after a respawn).
var auto_run_speed: float = 0.0

var _body: CharacterBody2D
var _state: StringName = &""
var _facing: int = 1
var _is_grounded: bool = false
var _was_grounded: bool = true
var _floor_snap: float = 0.0        # the body's own Snap Length

var _coyote_left: float = 0.0
var _buffer_left: float = 0.0
var _air_jumps_left: int = 0
var _can_cut_jump: bool = false     # rising from a jump the player started and still holds

var _is_dashing: bool = false
var _dash_dir: int = 1
var _dash_left: float = 0.0
var _dash_cooldown_left: float = 0.0
var _air_dashes_left: int = 0

var _wall_dir: int = 0              # side of the last touched wall, -1 / 1
var _wall_left: float = 0.0         # seconds a wall jump is still allowed
var _is_wall_sliding: bool = false
var _steer_lock_left: float = 0.0

var _is_climbing: bool = false
var _ladder_lock_left: float = 0.0

func _ready() -> void:
	# Supports being attached either directly to CharacterBody2D or under Player/Components
	_body = get_parent() as CharacterBody2D
	if not _body and get_parent():
		_body = get_parent().get_parent() as CharacterBody2D
	assert(_body != null, "SideScrollerMover must be a child of CharacterBody2D or Player/Components")
	auto_run_speed = run_speed
	_floor_snap = _body.floor_snap_length

# Paused by a StateMachine or by death: the rest of the dash is lost, not continued later.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED and _is_dashing:
		_end_dash()

func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	var stick := Vector2.ZERO
	var wants_dash := false
	if input_enabled:
		stick = Vector2(Input.get_axis(left_action, right_action), Input.get_axis(up_action, down_action))
		if Input.is_action_just_pressed(jump_action):
			_buffer_left = maxf(jump_buffer_time, delta)
		wants_dash = enable_dash and Input.is_action_just_pressed(dash_action)
	var steer := stick.x
	if auto_run:
		steer = auto_run_direction
		auto_run_speed = minf(auto_run_speed + auto_run_ramp * delta, maxf(auto_run_max_speed, run_speed))

	_update_contacts(delta)
	if wants_dash:
		dash(int(signf(steer)))
	if not _is_dashing and not _is_climbing:
		_try_grab_ladder(stick.y)
	if _buffer_left > 0.0:
		_use_buffered_jump(stick.y)

	if _is_climbing:
		_process_climb(stick)
	elif _is_dashing:
		_process_dash(delta)
	else:
		_process_run_and_air(steer, delta)

# ==============================================================================
# PUBLIC API
# ==============================================================================
## Jumps if a ground, wall or air jump is possible right now. Always full height. Returns whether it did.
func jump() -> bool:
	if _is_climbing or _is_grounded or _coyote_left > 0.0:
		_launch(&"jump")
	elif _wall_left > 0.0:
		_launch(&"wall_jump")
		_body.velocity.x = -_wall_dir * wall_jump_push
		_steer_lock_left = wall_jump_lock
		_face(-_wall_dir)
	elif _air_jumps_left > 0:
		_air_jumps_left -= 1
		_launch(&"air_jump")
	else:
		return false
	return true

## Dashes left (-1) or right (1); 0 = the way the body faces, or away from the wall it slides on.
## Returns false while `enable_dash` is off, on cooldown, or out of air dashes.
func dash(direction: int = 0) -> bool:
	if not enable_dash or _is_dashing or _dash_cooldown_left > 0.0:
		return false
	if not _is_grounded and not _is_climbing:
		if _air_dashes_left <= 0:
			return false
		_air_dashes_left -= 1
	if _is_wall_sliding:
		direction = -_wall_dir
	_dash_dir = signi(direction) if direction != 0 else _facing
	_face(_dash_dir)
	_is_dashing = true
	_is_climbing = false
	_is_wall_sliding = false
	_can_cut_jump = false
	_dash_left = dash_duration
	_dash_cooldown_left = dash_cooldown
	_set_state(&"dash")
	action_triggered.emit(&"dash_start")
	return true

# ==============================================================================
# SHARED STATE
# ==============================================================================
func _tick_timers(delta: float) -> void:
	_coyote_left -= delta
	_buffer_left -= delta
	_wall_left -= delta
	_steer_lock_left -= delta
	_dash_cooldown_left -= delta
	_ladder_lock_left -= delta

## Reads floor and walls, and refills what they give back (coyote time, air jumps, air dashes).
func _update_contacts(delta: float) -> void:
	# A body already moving up (jump() from code, a bounce pad setting velocity) is leaving the floor.
	_is_grounded = _body.is_on_floor() and _body.velocity.y >= -1.0
	if _is_grounded:
		_coyote_left = maxf(coyote_time, delta)
		_wall_left = 0.0
		_is_wall_sliding = false
	elif enable_wall_moves and not _is_climbing:
		var side := _find_wall()
		if side != 0:
			_wall_dir = side
			_wall_left = maxf(coyote_time, delta)
	if _is_grounded or _is_climbing:
		_air_jumps_left = air_jumps
		_air_dashes_left = air_dashes

## Side of a wall within WALL_REACH: -1, 1, or 0 for none. The facing side wins in narrow shafts.
func _find_wall() -> int:
	var collision := KinematicCollision2D.new()
	for side: int in [_facing, -_facing]:
		if _body.test_move(_body.global_transform, Vector2(side * WALL_REACH, 0.0), collision) \
				and absf(collision.get_normal().x) > 0.9:
			return side
	return 0

func _face(dir: int) -> void:
	if dir != 0 and dir != _facing:
		_facing = dir
		facing_changed.emit(Vector2(dir, 0.0))

func _set_state(new_state: StringName) -> void:
	if _state != new_state:
		_state = new_state
		state_changed.emit(_state)

# ==============================================================================
# RUN, JUMP, FALL
# ==============================================================================
func _use_buffered_jump(stick_y: float) -> void:
	var is_down_held := stick_y > VERTICAL_THRESHOLD
	if is_down_held and _is_climbing:
		_buffer_left = 0.0
		_leave_ladder()
	elif is_down_held and enable_drop_through and _is_grounded and _can_drop():
		_buffer_left = 0.0
		_drop_through()
		action_triggered.emit(&"drop")
	elif jump():
		_can_cut_jump = true

func _launch(action: StringName) -> void:
	_body.velocity.y = -2.0 * jump_height / time_to_peak
	_is_grounded = false
	_was_grounded = false
	_coyote_left = 0.0
	_buffer_left = 0.0
	_wall_left = 0.0
	_can_cut_jump = false
	if _is_dashing:
		_end_dash()
	if _is_climbing:
		_is_climbing = false
		_ladder_lock_left = LADDER_REGRAB_DELAY
	action_triggered.emit(action)

func _process_run_and_air(steer: float, delta: float) -> void:
	if _steer_lock_left <= 0.0:
		var rate := acceleration if steer != 0.0 else friction
		if not _is_grounded:
			rate *= air_control
		var top_speed := auto_run_speed if auto_run else run_speed
		_body.velocity.x = move_toward(_body.velocity.x, steer * top_speed, rate * delta)
		_face(int(signf(steer)))

	if _is_grounded:
		_body.velocity.y = 0.0 # floor snapping keeps the body on slopes and steps
	else:
		if _can_cut_jump and not Input.is_action_pressed(jump_action):
			_can_cut_jump = false
			if _body.velocity.y < 0.0:
				_body.velocity.y *= 1.0 - jump_cut
		_apply_half_gravity(delta)
		# _wall_left is full only while the wall is touched in this very tick.
		_is_wall_sliding = _wall_left >= maxf(coyote_time, delta) and int(signf(steer)) == _wall_dir \
				and _body.velocity.y > 0.0
		if _is_wall_sliding:
			_body.velocity.y = minf(_body.velocity.y, wall_slide_speed)

	_move(delta)

	if _body.is_on_floor():
		_can_cut_jump = false
		if not _was_grounded:
			action_triggered.emit(&"land")
		_was_grounded = true
		_set_state(&"run" if absf(_body.velocity.x) > MIN_RUN_SPEED else &"idle")
		return
	_was_grounded = false
	if _is_wall_sliding:
		_set_state(&"wall_slide")
	else:
		_apply_half_gravity(delta)
		_set_state(&"jump" if _body.velocity.y < 0.0 else &"fall")

## Snaps far enough to stay on the floor when running or dashing down a slope.
func _move(delta: float) -> void:
	_body.floor_snap_length = maxf(_floor_snap,
			absf(_body.velocity.x) * delta * tan(_body.floor_max_angle) + 1.0)
	_body.move_and_slide()

## Half of a tick's gravity before the move and half after it: the jump then reaches exactly
## `jump_height` in `time_to_peak`, at any physics tick rate.
func _apply_half_gravity(delta: float) -> void:
	var time := time_to_peak if _body.velocity.y < 0.0 else time_to_fall
	var gravity := 2.0 * jump_height / (time * time)
	_body.velocity.y = minf(_body.velocity.y + gravity * delta * 0.5, max_fall_speed)

# ==============================================================================
# DASH
# ==============================================================================
func _process_dash(delta: float) -> void:
	_body.velocity = Vector2(_dash_dir * dash_speed, 0.0)
	_move(delta)
	_was_grounded = _body.is_on_floor()
	_dash_left -= delta
	if _dash_left <= 0.0 or _body.is_on_wall():
		_end_dash()

func _end_dash() -> void:
	_is_dashing = false
	_body.velocity.x = _dash_dir * (auto_run_speed if auto_run else run_speed)
	action_triggered.emit(&"dash_end")

# ==============================================================================
# ONE-WAY PLATFORMS
# ==============================================================================
## True if nothing solid is under the feet, only one-way platforms (which let a body through from inside).
func _can_drop() -> bool:
	var inside := _body.global_transform.translated(Vector2.DOWN * DROP_DISTANCE)
	return not _body.test_move(inside, Vector2.DOWN)

func _drop_through() -> void:
	_body.global_position.y += DROP_DISTANCE
	_body.velocity.y = 0.0
	_is_grounded = false
	_coyote_left = 0.0

# ==============================================================================
# LADDERS
# ==============================================================================
func _try_grab_ladder(stick_y: float) -> void:
	if not enable_ladders or _ladder_lock_left > 0.0 or absf(stick_y) <= VERTICAL_THRESHOLD:
		return
	var rect := _get_body_rect()
	if stick_y > 0.0 and _is_grounded:
		# Standing on top of a ladder: climb down through the platform.
		if not _is_ladder_at(Vector2(rect.get_center().x, rect.end.y + DROP_DISTANCE + 1.0)) or not _can_drop():
			return
		_drop_through()
	elif not _is_ladder_at(rect.get_center()):
		return
	_is_climbing = true
	_is_wall_sliding = false
	_can_cut_jump = false

func _process_climb(stick: Vector2) -> void:
	if stick.y > 0.0 and _body.is_on_floor() and _can_drop():
		_drop_through() # a one-way platform crosses the ladder
	var start_y := _body.global_position.y
	_body.velocity = stick * climb_speed
	_body.move_and_slide()
	_face(int(signf(stick.x)))

	if not _is_on_ladder() and stick.y < 0.0:
		# Over the top: step onto the platform there, or stay on the last rung if there is none.
		_body.floor_snap_length = start_y - _body.global_position.y + DROP_DISTANCE
		_body.apply_floor_snap()
		if not _body.is_on_floor():
			_body.global_position.y = start_y
	if _body.is_on_floor() and (stick.y < 0.0 or not _can_drop()):
		_leave_ladder()
		_was_grounded = true
		_set_state(&"idle")
	elif not _is_on_ladder():
		_leave_ladder()
	else:
		_set_state(&"climb" if stick != Vector2.ZERO else &"climb_idle")

func _leave_ladder() -> void:
	_is_climbing = false
	_was_grounded = false
	_ladder_lock_left = LADDER_REGRAB_DELAY
	_body.velocity = Vector2.ZERO

func _is_on_ladder() -> bool:
	var rect := _get_body_rect()
	return _is_ladder_at(rect.get_center()) or _is_ladder_at(Vector2(rect.get_center().x, rect.end.y - 1.0))

func _is_ladder_at(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = ladder_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for hit in _body.get_world_2d().direct_space_state.intersect_point(query):
		if (hit.collider as Node).is_in_group(ladder_group):
			return true
	return false

## Global bounds of the body's collision shapes (just its position while the shape slots are empty).
func _get_body_rect() -> Rect2:
	var rect := Rect2()
	for child in _body.get_children():
		var node := child as CollisionShape2D
		if node != null and node.shape != null and not node.disabled:
			var shape_rect := node.transform * node.shape.get_rect()
			rect = shape_rect if rect.size == Vector2.ZERO else rect.merge(shape_rect)
	return _body.global_transform * rect
