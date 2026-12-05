class_name UiFeel
extends Node
## Game feel for a menu: hover/focus scale, press punch and UI sounds for every button and slider under
## `target` (default: this node's parent). Put one UiFeel in each menu and point it at a UiFeelProfile.
## Works with any BaseButton (Button, TextureButton, Art* controls, CheckButton, OptionButton) and Slider.
## A sub-tree that has its own UiFeel (e.g. a SettingsPanel inside a menu) is left to that one.
## UI sounds always play once (a looping file gets a non-looping copy and a warning), and each kind
## (hover, press, toggle, slide) keeps a single voice: a new one cuts the previous, so nothing piles up.
## Controls are collected once, when the menu is ready.

const NAVIGATION_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

## Motion and sounds. Empty = no feedback.
@export var profile: UiFeelProfile
## Root of the controls to enhance. Empty = this node's parent.
@export var target: Control

var _state: Dictionary = {}   # Control -> {hover, focus, down: bool, tween: Tween}
var _last_slide_msec: int = 0
var _voices: Dictionary = {}     # sound kind -> AudioManager voice id
var _one_shots: Dictionary = {}  # AudioStream -> the stream itself, or a non-looping copy

func _ready() -> void:
	var root := target if target else get_parent() as Control
	if root == null:
		return
	_collect(root)

func _collect(node: Node) -> void:
	if node is BaseButton or node is Slider:
		_register(node as Control)
	for child in node.get_children():
		if child != self and not _has_own_feel(child):
			_collect(child)

func _has_own_feel(node: Node) -> bool:
	for child in node.get_children():
		if child is UiFeel:
			return true
	return false

func _register(control: Control) -> void:
	_state[control] = {&"hover": false, &"focus": false, &"down": false, &"tween": null}
	control.mouse_entered.connect(_on_hover.bind(control, true))
	control.mouse_exited.connect(_on_hover.bind(control, false))
	control.focus_entered.connect(_on_focus.bind(control, true))
	control.focus_exited.connect(_on_focus.bind(control, false))
	control.resized.connect(_center_pivot.bind(control))
	_center_pivot(control)

	if control is BaseButton:
		var button := control as BaseButton
		button.button_down.connect(_on_down.bind(control, true))
		button.button_up.connect(_on_down.bind(control, false))
		if button is CheckButton or button is CheckBox:
			button.toggled.connect(func(_on: bool) -> void: _play(&"toggle", _toggle_sound()))
		else:
			button.pressed.connect(func() -> void: _play(&"press", profile.press_sound if profile else null))
	elif control is Slider:
		var slider := control as Slider
		slider.drag_started.connect(_on_down.bind(control, true))
		slider.drag_ended.connect(func(_changed: bool) -> void: _on_down(control, false))
		slider.value_changed.connect(_on_slide)

func _on_hover(control: Control, hovered: bool) -> void:
	_state[control][&"hover"] = hovered
	if hovered and _is_enabled(control):
		_play(&"hover", profile.hover_sound if profile else null)
	_update_scale(control)

func _on_focus(control: Control, focused: bool) -> void:
	_state[control][&"focus"] = focused
	# Only navigation makes a sound; menus grabbing focus when they open stay quiet.
	if focused and _is_enabled(control) and _navigated_this_frame():
		_play(&"hover", profile.hover_sound if profile else null)
	_update_scale(control)

func _on_down(control: Control, down: bool) -> void:
	_state[control][&"down"] = down
	_update_scale(control)

func _on_slide(_value: float) -> void:
	if profile == null or profile.slide_sound == null:
		return
	var now := Time.get_ticks_msec()
	if now - _last_slide_msec >= int(profile.slide_sound_interval * 1000.0):
		_last_slide_msec = now
		_play(&"slide", profile.slide_sound)

func _update_scale(control: Control) -> void:
	if profile == null:
		return
	var state: Dictionary = _state[control]
	var goal := 1.0
	if _is_enabled(control):
		if state[&"down"]:
			goal = profile.press_scale
		elif state[&"hover"] or state[&"focus"]:
			goal = profile.hover_scale
	var old_tween: Tween = state[&"tween"]
	var running := old_tween != null and old_tween.is_running()
	if is_equal_approx(control.scale.x, goal) and not running:
		return
	if running:
		old_tween.kill()
	var tween := control.create_tween().set_ignore_time_scale(true) # menus ignore JuiceManager hitstop
	tween.set_trans(profile.tween_transition).set_ease(profile.tween_ease)
	tween.tween_property(control, "scale", Vector2.ONE * goal, profile.tween_time)
	state[&"tween"] = tween

func _center_pivot(control: Control) -> void:
	control.pivot_offset = control.size / 2.0

func _toggle_sound() -> AudioStream:
	if profile == null:
		return null
	return profile.toggle_sound if profile.toggle_sound else profile.press_sound

func _play(kind: StringName, stream: AudioStream) -> void:
	if stream == null:
		return
	AudioManager.stop_sfx(_voices.get(kind, -1))
	_voices[kind] = AudioManager.play_sfx(_one_shot(stream), profile.volume_db)

## UI sounds must end: a stream imported with loop on would play forever on the shared SFX player.
func _one_shot(stream: AudioStream) -> AudioStream:
	if _one_shots.has(stream):
		return _one_shots[stream]
	var result := stream
	var loops := false
	if stream is AudioStreamWAV:
		loops = (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	elif "loop" in stream: # AudioStreamOggVorbis, AudioStreamMP3
		loops = stream.get("loop")
	if loops:
		push_warning("UiFeel: '%s' is imported with loop on; playing it once. Turn loop off in its Import settings." % stream.resource_path)
		result = stream.duplicate()
		if result is AudioStreamWAV:
			(result as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
		else:
			result.set("loop", false)
	_one_shots[stream] = result
	return result

func _is_enabled(control: Control) -> bool:
	if control is BaseButton:
		return not (control as BaseButton).disabled
	if control is Slider:
		return (control as Slider).editable
	return true

func _navigated_this_frame() -> bool:
	for action in NAVIGATION_ACTIONS:
		if Input.is_action_just_pressed(action):
			return true
	return false
