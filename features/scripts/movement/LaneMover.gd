class_name LaneMover
extends Node
## Lane movement for lane runners and lane dodgers: the body slides between `lane_count` parallel
## lanes (one lane per press of left / right) and can hop over low things.
## Forward motion is not done here: lane runners usually scroll the world toward the player, or
## another component moves the body. The lane slide is applied as an offset, so both work together.
## Lanes may point in any direction (`lane_spacing`), e.g. slanted for a three-quarter view.

signal state_changed(new_state: StringName)  # ground_state (&"run") / &"jump"
signal action_triggered(action: StringName)  # &"lane_left", &"lane_right", &"lane_blocked", &"jump", &"land"
signal lane_changed(lane: int)

@export_group("Lanes")
@export_range(1, 9) var lane_count: int = 3
## Offset from one lane to the next (lane 0 -> lane 1). Any direction.
@export var lane_spacing: Vector2 = Vector2(96, 0)
## Lane the body stands on at start (0 = first). -1 = the middle lane.
@export var start_lane: int = -1
## Seconds for a slide from one lane to its neighbour.
@export var switch_time: float = 0.18
## State reported while on the ground (Player.gd plays the animation of the same name).
@export var ground_state: StringName = &"run"

@export_group("Input")
## Off = ignores input (scripted lanes via set_lane / jump keep working).
@export var input_enabled: bool = true
@export var left_action: StringName = &"move_left"
@export var right_action: StringName = &"move_right"
## Any of these starts a jump.
@export var jump_actions: Array[StringName] = [&"move_up", &"action_primary"]

@export_group("Jump")
@export var enable_jump: bool = true
## Peak lift of `jump_visual` in pixels.
@export var jump_height: float = 48.0
## Seconds from take-off to landing.
@export var jump_time: float = 0.55
## Direction the visual is lifted (up on screen by default).
@export var jump_direction: Vector2 = Vector2.UP
## Node lifted while airborne (the body itself stays on its lane). Empty = first Sprite2D /
## AnimatedSprite2D child of the body.
@export var jump_visual: Node2D
## Areas switched off while airborne (e.g. the body's Hurtbox, so ground hazards pass beneath).
## Pickups still see the body.
@export var airborne_disabled_areas: Array[Area2D] = []

var current_lane: int = 0  # lane the body is on or sliding to
var is_airborne: bool = false

var _body: Node2D
var _offset: float = 0.0       # applied lane position, in lanes (fractional while sliding)
var _jump_t: float = 0.0
var _visual_base: Vector2
var _state: StringName = &""

func _ready() -> void:
	_body = get_parent() as Node2D
	if not _body and get_parent():
		_body = get_parent().get_parent() as Node2D
	assert(_body != null, "LaneMover must be a child of a body or its Components node")
	current_lane = clampi(start_lane if start_lane >= 0 else lane_count / 2, 0, lane_count - 1)
	_offset = current_lane
	if jump_visual == null:
		for child in _body.get_children():
			if child is Sprite2D or child is AnimatedSprite2D:
				jump_visual = child
				break
	if jump_visual:
		_visual_base = jump_visual.position
	_set_state(ground_state)

func _physics_process(delta: float) -> void:
	if input_enabled:
		if Input.is_action_just_pressed(left_action):
			_step(-1)
		elif Input.is_action_just_pressed(right_action):
			_step(1)
		for action in jump_actions:
			if Input.is_action_just_pressed(action):
				jump()
				break
	_update_slide(delta)
	_update_jump(delta)

## Moves to `lane` (clamped). `instant` skips the slide.
func set_lane(lane: int, instant: bool = false) -> void:
	lane = clampi(lane, 0, lane_count - 1)
	if lane != current_lane:
		current_lane = lane
		lane_changed.emit(current_lane)
	if instant:
		_move_offset_to(current_lane)

## Starts a hop unless already airborne. Returns whether it started.
func jump() -> bool:
	if not enable_jump or is_airborne or jump_time <= 0.0:
		return false
	is_airborne = true
	_jump_t = 0.0
	_set_areas_enabled(false)
	_set_state(&"jump")
	action_triggered.emit(&"jump")
	return true

## Offset of `lane` from the start lane, in pixels (where things on that lane line up).
func get_lane_offset(lane: int) -> Vector2:
	return lane_spacing * float(lane - (start_lane if start_lane >= 0 else lane_count / 2))

func save_state() -> Dictionary:
	return {"lane": current_lane}

func load_state(data: Dictionary) -> void:
	set_lane(data.get("lane", current_lane), true)

## Saved during a slide: the place in the lane it is heading for.
func get_save_position() -> Vector2:
	var parent := _body.get_parent() as Node2D
	var goal := _body.position + lane_spacing * (current_lane - _offset)
	return parent.to_global(goal) if parent else goal

func _step(dir: int) -> void:
	var target := current_lane + dir
	if target < 0 or target >= lane_count:
		action_triggered.emit(&"lane_blocked")
		return
	set_lane(target)
	action_triggered.emit(&"lane_right" if dir > 0 else &"lane_left")

func _update_slide(delta: float) -> void:
	if is_equal_approx(_offset, current_lane):
		return
	var speed := 1.0 / maxf(switch_time, 0.001)
	_move_offset_to(move_toward(_offset, current_lane, speed * delta))

func _move_offset_to(lane_pos: float) -> void:
	_body.position += lane_spacing * (lane_pos - _offset)
	_offset = lane_pos

func _update_jump(delta: float) -> void:
	if not is_airborne:
		return
	_jump_t += delta / jump_time
	if _jump_t >= 1.0:
		is_airborne = false
		_set_visual_lift(0.0)
		_set_areas_enabled(true)
		_set_state(ground_state)
		action_triggered.emit(&"land")
		return
	_set_visual_lift(sin(_jump_t * PI) * jump_height)

func _set_visual_lift(lift: float) -> void:
	if jump_visual:
		jump_visual.position = _visual_base + jump_direction.normalized() * lift

func _set_areas_enabled(on: bool) -> void:
	for area in airborne_disabled_areas:
		if is_instance_valid(area):
			area.set_deferred(&"monitorable", on)

func _set_state(new_state: StringName) -> void:
	if _state != new_state:
		_state = new_state
		state_changed.emit(_state)
