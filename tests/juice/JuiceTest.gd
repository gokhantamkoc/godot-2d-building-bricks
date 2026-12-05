extends Node2D
## JUICE EYE TEST + BLUEPRINT for JuiceManager (Autoload: trauma screen shake + hitstop freeze frames).
##
## Run this scene (F6) and press the keys. The world shakes while the help text (CanvasLayer) stays put,
## and the sliding ore freezes during a hitstop while the shake keeps running.
## How it is wired (open the scene tree to see it):
##   Camera2D   the current camera; JuiceManager finds it by itself (no reference, no script)
##   Slider     Sprite2D moved in _process(delta): delta is 0 during a hitstop, so it freezes
##   HudLayer   CanvasLayer: UI never shakes
## Game code only emits SignalBus events, e.g. a HealthComponent when the player is hit:
##   SignalBus.hitstop_requested.emit(0.08)
##   SignalBus.camera_shake_requested.emit(0.6, 0.35)

const HELP := """JUICE EYE TEST   1 light shake · 2 heavy shake · 3 long rumble · 4 hitstop · SPACE hit (hitstop + shake) · R reset
The world shakes, the HUD does not. The ore freezes during a hitstop; the shake keeps running."""

const SLIDE_SPEED := 320.0
const SLIDE_HALF_RANGE := 360.0

@onready var _slider: Sprite2D = $Slider
@onready var _status: Label = %Status

var _slide_dir: float = 1.0
var _center_x: float

func _ready() -> void:
	%Help.text = HELP
	_center_x = _slider.position.x

func _process(delta: float) -> void:
	_slider.position.x += SLIDE_SPEED * _slide_dir * delta
	if absf(_slider.position.x - _center_x) >= SLIDE_HALF_RANGE:
		_slider.position.x = _center_x + SLIDE_HALF_RANGE * _slide_dir
		_slide_dir = -_slide_dir
	_status.text = "trauma %.2f    Engine.time_scale %.2f    hitstop %s" % [
		JuiceManager.trauma, Engine.time_scale, "ON" if JuiceManager.is_hitstopped else "off"]

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			SignalBus.camera_shake_requested.emit(0.3, 0.25)  # THE CORE CALL: light bump
		KEY_2:
			SignalBus.camera_shake_requested.emit(0.8, 0.5)   # explosion
		KEY_3:
			SignalBus.camera_shake_requested.emit(0.4, 2.0)   # earthquake / boss stomp rumble
		KEY_4:
			SignalBus.hitstop_requested.emit(0.15)            # THE CORE CALL: freeze frames
		KEY_SPACE:
			SignalBus.hitstop_requested.emit(0.08)            # a typical hit: short freeze + punchy shake
			SignalBus.camera_shake_requested.emit(0.6, 0.35)
		KEY_R:
			get_tree().reload_current_scene()
