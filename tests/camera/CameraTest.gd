extends Node2D
## CAMERA EYE TEST + BLUEPRINT for CameraFollow + CameraRoom (gd-camera-follow), top-down.
##
## Run this scene (F6), walk right through the doors and press the keys. Walls are drawn by this script (test art).
## How it is wired (open the scene tree to see it):
##   Player/Camera2D   Camera2D + CameraFollow.gd; target is empty, so it follows its parent
##   Rooms/Cave        CameraRoom larger than the screen: the camera scrolls and stops at the walls
##   Rooms/Hallway     CameraRoom as large as the screen: the camera stands still
##   Rooms/BossArena   CameraRoom with zoom 0.7: the camera pulls back on entering
##   Boss              Marker2D, looked at with focus_on()
## Side view (platformer vertical mode): CameraPlatformerTest.tscn.

const HELP := """CAMERA TEST   WASD/arrows move · SPACE dash · 1 dead zone · 2 look-ahead · 3 smoothing · 4 zoom_to(1.6) / reset_zoom
F focus on the boss for 1.5 s · T teleport to the start + snap · X shake · R reset
Yellow box = dead zone, white cross = camera centre"""

const DEAD_ZONE := Vector2(220, 140)
const ROOM_COLORS := [Color(0.16, 0.2, 0.28), Color(0.2, 0.27, 0.2), Color(0.3, 0.18, 0.2)]

@onready var _player: CharacterBody2D = $Player
@onready var _camera: CameraFollow = $Player/Camera2D
@onready var _boss: Marker2D = $Boss
@onready var _status: Label = %Status

var _is_zoomed: bool = false
var _default_look_ahead: Vector2
var _default_smoothing: float

func _ready() -> void:
	%Help.text = HELP
	_default_look_ahead = _camera.look_ahead
	_default_smoothing = _camera.smoothing_speed

func _process(_delta: float) -> void:
	var room := _camera.current_room
	_status.text = "room %s    zoom %.2f    dead zone %s    look-ahead %s    smoothing %.1f%s" % [
		room.name if room else &"none", _camera.zoom.x, _camera.dead_zone, _camera.look_ahead,
		_camera.smoothing_speed, "    FOCUS" if _camera.is_focusing() else ""]
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_camera.dead_zone = DEAD_ZONE if _camera.dead_zone == Vector2.ZERO else Vector2.ZERO
		KEY_2:
			_camera.look_ahead = _default_look_ahead if _camera.look_ahead == Vector2.ZERO else Vector2.ZERO
		KEY_3:
			_camera.smoothing_speed = _default_smoothing if _camera.smoothing_speed == 0.0 else 0.0
		KEY_4:
			_is_zoomed = not _is_zoomed
			if _is_zoomed:
				_camera.zoom_to(1.6)
			else:
				_camera.reset_zoom()
		KEY_F:
			_camera.focus_on(_boss, 1.5, 1.2, 0.9)  # THE CORE CALL for "look over there" moments
		KEY_T:
			_player.global_position = $Start.global_position
			_camera.snap()  # no glide after a teleport or respawn
		KEY_X:
			SignalBus.camera_shake_requested.emit(0.8, 0.5)  # JuiceManager shakes any current camera
		KEY_R:
			get_tree().reload_current_scene()

# --- Test art only ---
func _draw() -> void:
	for i in $Rooms.get_child_count():
		var room := $Rooms.get_child(i) as CameraRoom
		var rect := room.get_limits()
		draw_rect(rect, ROOM_COLORS[i])
		for x in range(int(rect.position.x), int(rect.end.x), 100):
			draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(1, 1, 1, 0.06))
		for y in range(int(rect.position.y), int(rect.end.y), 100):
			draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(1, 1, 1, 0.06))
	for wall: CollisionShape2D in $Walls.get_children():
		draw_rect(wall.transform * wall.shape.get_rect(), Color(0.45, 0.47, 0.55))
	draw_circle(_boss.position, 60.0, Color(0.8, 0.25, 0.25))
	draw_circle(_player.position, 16.0, Color(0.3, 0.6, 1.0))
	var center := _camera.global_position
	draw_line(center - Vector2(8, 0), center + Vector2(8, 0), Color.WHITE, 2.0)
	draw_line(center - Vector2(0, 8), center + Vector2(0, 8), Color.WHITE, 2.0)
	draw_rect(Rect2(center - _camera.dead_zone * 0.5, _camera.dead_zone), Color(1, 0.9, 0.3, 0.6), false, 2.0)
