extends Node2D
## MOVEMENT EYE TEST + BLUEPRINT for SideScrollerMover (gd-move-side-scroller), side view.
##
## Run this scene (F6). From left to right: a step one jump high, a stack of one-way platforms, a ladder,
## a gap, a wall-jump shaft, a slope. Key 5 moves the player to an endless runner track.
## How it is wired (open the scene tree to see it):
##   Player/Components/SideScrollerMover   air_jumps 1, enable_dash, enable_wall_moves
##   Player/Components/HealthComponent     death_gravity 2100: killed in the air, the body still falls and lands
##   OneWay     StaticBody2D whose CollisionShape2Ds have One Way Collision on: down + jump drops through
##   Ladder     plain Area2D in group "ladder"; its top edge is level with the platform it leads to
##   Camera2D   CameraFollow in PLATFORMER mode, reads is_on_floor() from the moved body
## Everything is drawn by this script (test art); the player's colour shows its state.

const HELP := """SIDE SCROLLER TEST   A/D run · SPACE jump (tap = low, hold = high) · SHIFT dash · W/S climb · S+SPACE drop through a platform
1 air jump · 2 dash · 3 wall slide + wall jump · 4 coyote time + jump buffer · 5 auto-run track · K die · R reset"""

const TRACK_START := Vector2(60, 1970)
const TRACK_END_X := 4500.0
const LEVEL_FALL_Y := 1200.0
const TRACK_FALL_Y := 2300.0
const STATE_COLORS := {
	&"idle": Color(0.6, 0.65, 0.75), &"run": Color(0.3, 0.6, 1.0), &"jump": Color(0.4, 0.9, 0.5),
	&"fall": Color(0.95, 0.75, 0.3), &"dash": Color(1, 1, 1), &"wall_slide": Color(0.85, 0.5, 0.9),
	&"climb": Color(0.9, 0.5, 0.3), &"climb_idle": Color(0.65, 0.4, 0.3),
	&"die": Color(0.8, 0.2, 0.2),
}

@onready var _player: CharacterBody2D = $Player
@onready var _mover: SideScrollerMover = $Player/Components/SideScrollerMover
@onready var _health: HealthComponent = $Player/Components/HealthComponent
@onready var _camera: CameraFollow = $Camera2D
@onready var _status: Label = %Status

var _start: Vector2
var _state: StringName = &"idle"
var _facing: float = 1.0
var _actions: Array[StringName] = []
var _take_off_y: float = 0.0
var _peak: float = 0.0              # height of the last jump, to compare with jump_height

func _ready() -> void:
	%Help.text = HELP
	_start = _player.position
	_mover.state_changed.connect(func(state: StringName) -> void: _state = state)
	_health.state_changed.connect(func(state: StringName) -> void: _state = state)
	_mover.facing_changed.connect(func(dir: Vector2) -> void: _facing = dir.x)
	_mover.action_triggered.connect(_on_action_triggered)

func _on_action_triggered(action: StringName) -> void:
	_actions.push_front(action)
	_actions.resize(mini(_actions.size(), 6))
	if action == &"jump":
		_take_off_y = _player.position.y
		_peak = 0.0

func _physics_process(_delta: float) -> void:
	_peak = maxf(_peak, _take_off_y - _player.position.y) if _state == &"jump" else _peak
	if _mover.auto_run:
		if _player.position.x > TRACK_END_X:
			_place(TRACK_START) # endless: keep the speed
		elif _player.position.y > TRACK_FALL_Y:
			_place(TRACK_START)
			_mover.auto_run_speed = _mover.run_speed # start the ramp again
	elif _player.position.y > LEVEL_FALL_Y:
		_place(_start)

func _place(point: Vector2) -> void:
	_player.position = point
	_player.velocity = Vector2.ZERO
	_camera.snap()

func _process(_delta: float) -> void:
	_status.text = "state %s    speed (%d, %d)    last jump %d / %d px    auto-run speed %d\nair jumps %d    dash %s    walls %s    coyote %.2f  buffer %.2f\nactions: %s" % [
		_state, _player.velocity.x, _player.velocity.y, _peak, _mover.jump_height, _mover.auto_run_speed,
		_mover.air_jumps, _mover.enable_dash, _mover.enable_wall_moves, _mover.coyote_time, _mover.jump_buffer_time,
		"  <  ".join(_actions)]
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_mover.air_jumps = 0 if _mover.air_jumps > 0 else 1
		KEY_2:
			_mover.enable_dash = not _mover.enable_dash
		KEY_3:
			_mover.enable_wall_moves = not _mover.enable_wall_moves
		KEY_4:
			var is_on := _mover.coyote_time > 0.0
			_mover.coyote_time = 0.0 if is_on else 0.1
			_mover.jump_buffer_time = 0.0 if is_on else 0.12
		KEY_5:
			_mover.auto_run = not _mover.auto_run
			_mover.auto_run_speed = _mover.run_speed
			_place(TRACK_START if _mover.auto_run else _start)
		KEY_K:
			_health.kill()
		KEY_R:
			get_tree().reload_current_scene()

# --- Test art only ---
func _draw() -> void:
	draw_rect(Rect2(-600, -400, 5800, 3000), Color(0.16, 0.2, 0.28))
	for x in range(-600, 5200, 100):
		draw_line(Vector2(x, -400), Vector2(x, 2600), Color(1, 1, 1, 0.06))
	for y in range(-400, 2600, 100):
		draw_line(Vector2(-600, y), Vector2(5200, y), Color(1, 1, 1, 0.06))
	var ladder: CollisionShape2D = $Ladder/CollisionShape2D
	var rungs := ladder.transform * ladder.shape.get_rect()
	for y in range(int(rungs.position.y), int(rungs.end.y), 16):
		draw_line(Vector2(rungs.position.x, y + 8), Vector2(rungs.end.x, y + 8), Color(0.75, 0.55, 0.3), 4.0)
	for child in $Solid.get_children():
		if child is CollisionShape2D:
			draw_rect(child.transform * child.shape.get_rect(), Color(0.45, 0.47, 0.55))
		elif child is CollisionPolygon2D:
			draw_colored_polygon(child.polygon, Color(0.45, 0.47, 0.55))
	for platform: CollisionShape2D in $OneWay.get_children():
		draw_rect(platform.transform * platform.shape.get_rect(), Color(0.5, 0.75, 0.6))
	var body := Rect2(_player.position - Vector2(14, 24), Vector2(28, 48))
	draw_rect(body, STATE_COLORS.get(_state, Color.WHITE))
	draw_circle(_player.position + Vector2(_facing * 7.0, -12), 4.0, Color.BLACK)
