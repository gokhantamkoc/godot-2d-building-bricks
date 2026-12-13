class_name CameraFollow
extends Camera2D
## Camera that follows a target: smoothing, dead zone, velocity look-ahead, platformer vertical mode,
## room limits (CameraRoom), smooth zoom, and a temporary focus on something else.
##
## Attach it to a Camera2D under the Player or in Main; it moves on its own either way.
## Level-wide limits are Camera2D's own Limit settings. While the target is inside a CameraRoom, that
## room's rectangle (and zoom) is used instead.
## Shake is not done here: JuiceManager adds it through `offset`, which this script never touches.

## The target entered another CameraRoom (null = it is in no room).
signal room_changed(room: CameraRoom)
## A focus_on() ended and the view starts gliding back to the target.
signal focus_finished

enum VerticalMode {
	FOLLOW,     ## Follow up and down like left and right (top-down, flying).
	PLATFORMER, ## Ignore jumps; settle when the target lands, catch up on long falls.
}

## Furthest the target may get from the view centre, as a share of the way to the screen edge.
const MAX_LAG := 0.8

## What to follow. Empty = the parent if it is a CharacterBody2D, else the first node in group "player".
@export var target: Node2D
## How fast the camera catches up (higher = tighter). 0 = locked to the target.
@export_range(0.0, 30.0, 0.1) var smoothing_speed: float = 6.0
## Size (world pixels) of the box the target can move in without moving the camera.
@export var dead_zone: Vector2 = Vector2.ZERO
## Seconds to glide to a new room, its zoom, or a new target.
@export_range(0.0, 5.0, 0.05) var transition_time: float = 0.6

@export_group("Look Ahead")
## How far (world pixels) the view leads in the direction of movement. (0, 0) = off.
@export var look_ahead: Vector2 = Vector2(80.0, 50.0)
## Target speed (pixels / second) at which the lead is at its full distance.
@export var look_ahead_full_speed: float = 200.0
## How fast the lead builds up and recentres.
@export_range(0.1, 20.0, 0.1) var look_ahead_smoothing: float = 2.5

@export_group("Vertical")
## PLATFORMER needs a CharacterBody2D target (it uses is_on_floor()).
@export var vertical_mode: VerticalMode = VerticalMode.FOLLOW
## PLATFORMER: the camera stays level until the target is this far above its last ground.
@export var jump_margin: float = 180.0
## PLATFORMER: the camera stays level until the target has fallen this far below its last ground.
@export var fall_margin: float = 60.0

## The CameraRoom the target is in, or null. Read-only.
var current_room: CameraRoom:
	get:
		return instance_from_id(_room_id) as CameraRoom if is_instance_id_valid(_room_id) else null

var _followed_id: int = 0            # instance id of the target being followed, 0 = none yet
var _room_id: int = 0
var _anchor := Vector2.ZERO          # target position after dead zone / platformer rules
var _lead := Vector2.ZERO            # current look-ahead
var _smooth := Vector2.ZERO          # smoothed follow position, before limits
var _use_level_limits: bool = true

var _blend_pending: bool = false     # the next solved position starts a glide from the current view
var _blend_offset := Vector2.ZERO    # distance from the solved position when the glide started
var _blend_time: float = 0.0
var _blend_elapsed: float = 0.0

var _base_zoom: float = 1.0          # the inspector zoom
var _code_zoom: float = 0.0          # zoom_to(), 0 = none
var _zoom_from: float = 1.0
var _zoom_to: float = 1.0
var _zoom_time: float = 0.0
var _zoom_elapsed: float = 0.0

var _is_focusing: bool = false
var _focus: Node2D
var _focus_zoom: float = 0.0
var _focus_blend: float = 0.0
var _focus_left: float = 0.0         # seconds until release, INF = until release_focus()

func _ready() -> void:
	# This script does the moving, so Camera2D's own smoothing / drag / limit clamping stay off.
	position_smoothing_enabled = false
	drag_horizontal_enabled = false
	drag_vertical_enabled = false
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	_use_level_limits = limit_enabled
	limit_enabled = false
	# After the movers, so the camera sees this tick's position and is_on_floor().
	process_physics_priority = 100
	# Do not inherit the player's movement when placed under it.
	var start := global_position
	top_level = true
	global_position = start
	_anchor = start
	_smooth = start
	_base_zoom = zoom.x
	_zoom_from = _base_zoom
	_zoom_to = _base_zoom

func _physics_process(delta: float) -> void:
	if _is_focusing:
		_focus_left -= delta
		if _focus_left <= 0.0 or not is_instance_valid(_focus):
			release_focus()
	if not is_instance_valid(target):
		target = _find_target()
	if target != null:
		if _followed_id == 0:
			snap()
			return
		if target.get_instance_id() != _followed_id:
			_reset_follow()
			_start_blend(transition_time)
		_update_follow(delta)
		_update_room()
	_apply(delta)

# ==============================================================================
# PUBLIC API
# ==============================================================================
## Jumps to the target (and its room) at once. Call it after a respawn or teleport.
func snap() -> void:
	if not is_instance_valid(target):
		target = _find_target()
	if target != null:
		_reset_follow()
		_update_room()
	_start_blend(0.0)
	_zoom_time = 0.0
	_zoom_elapsed = 0.0
	_zoom_to = _get_zoom_goal()
	_apply(0.0)
	reset_physics_interpolation()

## Looks at `node` (boss, door, a Marker2D) and then returns to the target.
## `hold` = seconds to stay after the glide arrives, 0 = until release_focus().
## `focus_zoom` = zoom while looking, 0 = leave the zoom alone.
func focus_on(node: Node2D, hold: float = 0.0, focus_zoom: float = 0.0, blend_time: float = 0.6) -> void:
	if not is_instance_valid(node):
		return
	_is_focusing = true
	_focus = node
	_focus_zoom = focus_zoom
	_focus_blend = blend_time
	_focus_left = blend_time + hold if hold > 0.0 else INF
	_zoom_time = blend_time
	_start_blend(blend_time)

## Ends focus_on() and glides back to the target.
func release_focus() -> void:
	if not _is_focusing:
		return
	_is_focusing = false
	_focus = null
	_focus_zoom = 0.0
	_zoom_time = _focus_blend
	_start_blend(_focus_blend)
	focus_finished.emit()

func is_focusing() -> bool:
	return _is_focusing

## Smoothly zooms to `value` (2 = twice as close). Wins over room zoom until reset_zoom().
func zoom_to(value: float, time: float = 0.5) -> void:
	_code_zoom = maxf(value, 0.01)
	_zoom_time = time

## Returns to the room's zoom, or to the zoom set in the inspector.
func reset_zoom(time: float = 0.5) -> void:
	_code_zoom = 0.0
	_zoom_time = time

# ==============================================================================
# FOLLOW
# ==============================================================================
func _find_target() -> Node2D:
	if get_parent() is CharacterBody2D:
		return get_parent()
	return get_tree().get_first_node_in_group(&"player") as Node2D

func _reset_follow() -> void:
	_followed_id = target.get_instance_id()
	_anchor = target.global_position
	_smooth = _anchor
	_lead = Vector2.ZERO

func _update_follow(delta: float) -> void:
	var point := target.global_position
	var previous := _anchor
	var half := dead_zone * 0.5
	_anchor.x = clampf(_anchor.x, point.x - half.x, point.x + half.x)

	var body := target as CharacterBody2D
	var is_platformer := vertical_mode == VerticalMode.PLATFORMER and body != null
	if not is_platformer:
		_anchor.y = clampf(_anchor.y, point.y - half.y, point.y + half.y)
	elif body.is_on_floor():
		_anchor.y = point.y
	else:
		_anchor.y = clampf(_anchor.y, point.y - fall_margin, point.y + jump_margin)

	# Measured on the anchor, so it works with any mover and moving inside the dead zone adds no lead.
	var velocity := (_anchor - previous) / delta
	var lead_goal := (velocity / maxf(look_ahead_full_speed, 1.0)).limit_length() * look_ahead
	if is_platformer:
		lead_goal.y = 0.0
	_lead = _lead.lerp(lead_goal, _weight(look_ahead_smoothing, delta))
	_smooth = _smooth.lerp(_anchor + _lead, _weight(smoothing_speed, delta))
	# However fast it falls or dashes, the target never outruns the view.
	var reach := get_viewport_rect().size / zoom * 0.5 * MAX_LAG
	_smooth = _smooth.clamp(point - reach, point + reach)

## Frame-rate independent lerp weight.
func _weight(speed: float, delta: float) -> float:
	return 1.0 if speed <= 0.0 else 1.0 - exp(-speed * delta)

# ==============================================================================
# ROOMS & LIMITS
# ==============================================================================
func _update_room() -> void:
	var room := _find_room(target.global_position, current_room)
	var id := room.get_instance_id() if room else 0
	if id == _room_id:
		return
	_room_id = id
	_zoom_time = transition_time
	if not _is_focusing: # a focus keeps its own view; the room applies on the way back
		_start_blend(transition_time)
	room_changed.emit(room)

## The room with the highest priority at `point`. On a tie `current` is kept, so overlaps do not flicker.
func _find_room(point: Vector2, current: CameraRoom) -> CameraRoom:
	var best: CameraRoom = current if current != null and current.contains(point) else null
	for node in get_tree().get_nodes_in_group(CameraRoom.GROUP):
		var room := node as CameraRoom
		if room != null and room.contains(point) and (best == null or room.priority > best.priority):
			best = room
	return best

func _clamp_to_limits(point: Vector2, room: CameraRoom) -> Vector2:
	var limits: Rect2
	if room != null:
		limits = room.get_limits()
	elif _use_level_limits:
		limits = Rect2(limit_left, limit_top, limit_right - limit_left, limit_bottom - limit_top)
	else:
		return point
	var view := get_viewport_rect().size / zoom
	for axis in 2:
		if limits.size[axis] <= view[axis]:
			point[axis] = limits.get_center()[axis] # smaller than the screen: centre it
		else:
			point[axis] = clampf(point[axis], limits.position[axis] + view[axis] * 0.5,
					limits.end[axis] - view[axis] * 0.5)
	return point

# ==============================================================================
# GLIDES (position and zoom)
# ==============================================================================
func _start_blend(time: float) -> void:
	_blend_pending = true
	_blend_time = time
	_blend_elapsed = 0.0

func _get_zoom_goal() -> float:
	if _is_focusing and _focus_zoom > 0.0:
		return _focus_zoom
	if _code_zoom > 0.0:
		return _code_zoom
	var room := current_room
	return room.zoom if room != null and room.zoom > 0.0 else _base_zoom

func _apply(delta: float) -> void:
	# Zoom first: the limits depend on how much of the world is visible.
	var zoom_goal := _get_zoom_goal()
	if not is_equal_approx(zoom_goal, _zoom_to):
		_zoom_from = zoom.x
		_zoom_to = zoom_goal
		_zoom_elapsed = 0.0
	if not is_equal_approx(zoom.x, _zoom_to):
		_zoom_elapsed += delta
		# Interpolated as a ratio, so zooming in and out feels equally fast.
		zoom = Vector2.ONE * _zoom_from * pow(_zoom_to / _zoom_from, _ease(_zoom_elapsed, _zoom_time))

	var solved: Vector2
	if _is_focusing:
		solved = _clamp_to_limits(_focus.global_position, _find_room(_focus.global_position, null))
	else:
		solved = _clamp_to_limits(_smooth, current_room)
	if _blend_pending:
		_blend_pending = false
		_blend_offset = global_position - solved
	_blend_elapsed += delta
	global_position = solved + _blend_offset * (1.0 - _ease(_blend_elapsed, _blend_time))

func _ease(elapsed: float, time: float) -> float:
	return 1.0 if time <= 0.0 else smoothstep(0.0, 1.0, elapsed / time)
