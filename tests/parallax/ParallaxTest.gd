extends Node2D
## PARALLAX EYE TEST + BLUEPRINT for ParallaxBackdrop and BackdropLayer (gd-world-parallax), side view.
##
## Run this scene (F6) and walk right: forest first, then through the opening into the cave, where the
## backdrop changes and the camera zooms out. Stand behind the tall grass to see the foreground fade.
## How it is wired (open the scene tree to see it):
##   Forest     ParallaxBackdrop at the camera's start position, haze_color, blur and covered_alpha set
##     Sky 1.0, Clouds 0.9 (drift), Mountains 0.75, Hills 0.5, Trees 0.25, GrassFront -0.35
##   Cave       a second ParallaxBackdrop, hidden in the inspector until its fade_in()
##   CaveRoom   CameraRoom with its own zoom; _on_room_changed() below swaps the backdrops
##   Camera2D   CameraFollow in PLATFORMER mode; the backdrops find the view on their own
## The run and jump below are test code only; games use a movement brick.

const HELP := """PARALLAX TEST   A/D or arrows run · SPACE jump · Z / X camera zoom · C zoom reset · K shake
1 haze · 2 blur · 3 foreground fade · 4 zoom depth · 5 vertical scroll · 6 swap backdrop · R reset"""

const RUN_SPEED := 340.0
const JUMP_SPEED := 620.0
const GRAVITY := 1400.0
const FADE_TIME := 1.2

@onready var _player: CharacterBody2D = $Player
@onready var _camera: CameraFollow = $Camera2D
@onready var _forest: ParallaxBackdrop = $Forest
@onready var _cave: ParallaxBackdrop = $Cave
@onready var _status: Label = %Status

var _is_in_cave: bool = false
var _zoom: float = 1.0
@onready var _haze: float = _forest.haze_color.a
@onready var _blur: float = _forest.blur
@onready var _covered_alpha: float = _forest.covered_alpha

func _ready() -> void:
	%Help.text = HELP
	_camera.room_changed.connect(_on_room_changed)

func _on_room_changed(room: CameraRoom) -> void:
	_show_cave(room == $CaveRoom)

func _show_cave(is_cave: bool) -> void:
	_is_in_cave = is_cave
	var shown := _cave if is_cave else _forest
	var hidden_one := _forest if is_cave else _cave
	shown.fade_in(FADE_TIME)
	hidden_one.fade_out(FADE_TIME)

func _physics_process(delta: float) -> void:
	_player.velocity.x = Input.get_axis("move_left", "move_right") * RUN_SPEED
	_player.velocity.y += GRAVITY * delta
	if _player.is_on_floor() and Input.is_action_just_pressed("action_primary"):
		_player.velocity.y = -JUMP_SPEED
	_player.move_and_slide()

func _process(_delta: float) -> void:
	_status.text = "haze %.2f    blur %.0f px    covered alpha %.2f    zoom depth %.0f    vertical scroll %.0f\nzoom %.2f    forest %.2f    cave %.2f    %d fps" % [
		_forest.haze_color.a, _forest.blur, _forest.covered_alpha, _forest.zoom_depth, _forest.vertical_scroll,
		_camera.zoom.x, _forest.opacity if _forest.visible else 0.0, _cave.opacity if _cave.visible else 0.0,
		Engine.get_frames_per_second()]
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_forest.haze_color.a = 0.0 if _forest.haze_color.a > 0.0 else _haze
			_cave.haze_color.a = _forest.haze_color.a
		KEY_2:
			_forest.blur = 0.0 if _forest.blur > 0.0 else _blur
			_cave.blur = _forest.blur
		KEY_3:
			_forest.covered_alpha = 1.0 if _forest.covered_alpha < 1.0 else _covered_alpha
		KEY_4:
			_forest.zoom_depth = 1.0 - _forest.zoom_depth
			_cave.zoom_depth = _forest.zoom_depth
		KEY_5:
			_forest.vertical_scroll = 1.0 - _forest.vertical_scroll
			_cave.vertical_scroll = _forest.vertical_scroll
		KEY_6:
			_show_cave(not _is_in_cave)
		KEY_Z, KEY_X:
			_zoom = clampf(_zoom * (1.25 if key.keycode == KEY_Z else 0.8), 0.5, 2.5)
			_camera.zoom_to(_zoom)
		KEY_C:
			_zoom = 1.0
			_camera.reset_zoom()
		KEY_K:
			SignalBus.camera_shake_requested.emit(0.8, 0.6)
		KEY_R:
			get_tree().reload_current_scene()

# --- Test art only: the solid level. The backdrop art is in samples/. ---
func _draw() -> void:
	for wall: CollisionShape2D in $Walls.get_children():
		draw_rect(wall.transform * wall.shape.get_rect(), Color(0.13, 0.12, 0.15))
	draw_circle(_player.position, 18.0, Color(1.0, 0.75, 0.3))
