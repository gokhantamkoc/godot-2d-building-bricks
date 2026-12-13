extends Node2D
## CAMERA EYE TEST + BLUEPRINT for CameraFollow in PLATFORMER vertical mode (gd-camera-follow), side view.
##
## Run this scene (F6): jump on the spot (the view stays level), climb the ledges (it settles on every landing),
## then run off the cliff on the right (it catches up with the fall).
## How it is wired (open the scene tree to see it):
##   Camera2D   in the level, not under the Player: CameraFollow.gd finds the node in group "player"
##              vertical_mode = PLATFORMER, dead_zone (60, 0), look_ahead (120, 0)
##              level-wide limits = Camera2D's own Limit settings (no CameraRoom needed)
## The run and jump below are test code only; games use a movement brick.

const HELP := """PLATFORMER CAMERA TEST   A/D or arrows run · SPACE jump · 1 vertical mode PLATFORMER / FOLLOW · R reset
Jumps keep the view level, landings settle it, long falls are caught up."""

const RUN_SPEED := 300.0
const JUMP_SPEED := 600.0
const GRAVITY := 1400.0

@onready var _player: CharacterBody2D = $Player
@onready var _camera: CameraFollow = $Camera2D
@onready var _status: Label = %Status

func _ready() -> void:
	%Help.text = HELP

func _physics_process(delta: float) -> void:
	_player.velocity.x = Input.get_axis("move_left", "move_right") * RUN_SPEED
	_player.velocity.y += GRAVITY * delta
	if _player.is_on_floor() and Input.is_action_just_pressed("action_primary"):
		_player.velocity.y = -JUMP_SPEED
	_player.move_and_slide()

func _process(_delta: float) -> void:
	_status.text = "vertical mode %s    on floor %s    player y %d    camera y %d" % [
		CameraFollow.VerticalMode.keys()[_camera.vertical_mode], _player.is_on_floor(),
		_player.position.y, _camera.position.y]
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			var is_platformer := _camera.vertical_mode == CameraFollow.VerticalMode.PLATFORMER
			_camera.vertical_mode = CameraFollow.VerticalMode.FOLLOW if is_platformer else CameraFollow.VerticalMode.PLATFORMER
		KEY_R:
			get_tree().reload_current_scene()

# --- Test art only ---
func _draw() -> void:
	draw_rect(Rect2(0, -200, 3200, 1600), Color(0.16, 0.2, 0.28))
	for x in range(0, 3200, 100):
		draw_line(Vector2(x, -200), Vector2(x, 1400), Color(1, 1, 1, 0.06))
	for y in range(-200, 1400, 100):
		draw_line(Vector2(0, y), Vector2(3200, y), Color(1, 1, 1, 0.06))
	for wall: CollisionShape2D in $Walls.get_children():
		draw_rect(wall.transform * wall.shape.get_rect(), Color(0.45, 0.47, 0.55))
	draw_circle(_player.position, 16.0, Color(0.3, 0.6, 1.0))
