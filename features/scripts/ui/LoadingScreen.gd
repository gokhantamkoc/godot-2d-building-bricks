class_name LoadingScreen
extends Control
## Lightweight loading screen shown by SceneLoader during scene transitions.
## Plain Controls only (no shaders, particles or animations) to leave CPU/GPU/RAM to the loader.
## Configure everything here, in res://scenes/ui_core/LoadingScreen.tscn:
##   backgrounds - simple images, one picked at random per load (empty = solid backdrop only)
##   tips        - short lines that teach the game while it loads; the player browses them with Left / Right

signal continue_requested

@export_group("Content")
## Simple, small images (one random per load). Keep them light: they are loaded for every transition.
@export var backgrounds: Array[Texture2D] = []
## Tips shown while loading. A random one first; the player browses the rest with the tip actions.
@export var tips: PackedStringArray = PackedStringArray()
@export var tip_prefix: String = "Tip: "
## Line under the tip telling the player how to browse (shown when there is more than one tip).
@export var tip_hint: String = "Left / Right: more tips"
@export var previous_tip_action: StringName = &"ui_left"
@export var next_tip_action: StringName = &"ui_right"

@export_group("Behaviour")
## Seconds the screen stays up at least, so it never just flashes and a tip can be read.
@export var minimum_display_time: float = 1.5
## Wait for any key / click / button after loading (lets players finish reading a tip).
@export var wait_for_input: bool = false
@export var continue_text: String = "Press any key to continue"
## Frame-rate cap while loading (0 = no cap). Lower = more CPU for loading, less GPU work.
@export var loading_max_fps: int = 30

@export_group("UI Controls")
@export var background_rect: TextureRect
@export var tip_label: Label
@export var progress_bar: ProgressBar
## Optional art version of the bar. Used instead of `progress_bar` once its `texture_progress` is set.
@export var art_progress_bar: TextureProgressBar
@export var status_label: Label

var _tip_order: Array[int] = []
var _tip_index: int = 0
var _waiting_for_input: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP # block clicks to anything underneath

	if background_rect:
		background_rect.texture = backgrounds.pick_random() if not backgrounds.is_empty() else null
	var use_art_bar := art_progress_bar != null and art_progress_bar.texture_progress != null
	for bar: Range in [progress_bar, art_progress_bar]:
		if bar:
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.step = 0.0
			bar.value = 0.0
	if progress_bar:
		progress_bar.visible = not use_art_bar
	if art_progress_bar:
		art_progress_bar.visible = use_art_bar
	if status_label:
		status_label.text = ""

	if tip_label:
		tip_label.visible = not tips.is_empty()
		if not tips.is_empty():
			for i in tips.size():
				_tip_order.append(i)
			_tip_order.shuffle()
			_show_tip(0)

## 0..1 loading progress.
func set_progress(value: float) -> void:
	for bar: Range in [progress_bar, art_progress_bar]:
		if bar:
			bar.value = clampf(value, 0.0, 1.0)

## Shows `continue_text` and resolves on the next key / mouse button / joypad button press.
func wait_for_continue() -> void:
	if status_label:
		status_label.text = continue_text
	_waiting_for_input = true
	await continue_requested
	_waiting_for_input = false

func show_error(message: String) -> void:
	if status_label:
		status_label.text = message

func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if tips.size() > 1 and InputMap.has_action(next_tip_action) and event.is_action(next_tip_action):
		get_viewport().set_input_as_handled()
		_show_tip(_tip_index + 1)
		return
	if tips.size() > 1 and InputMap.has_action(previous_tip_action) and event.is_action(previous_tip_action):
		get_viewport().set_input_as_handled()
		_show_tip(_tip_index - 1)
		return
	if not _waiting_for_input:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		continue_requested.emit()

func _show_tip(index: int) -> void:
	if not tip_label or tips.is_empty():
		return
	_tip_index = posmod(index, tips.size())
	tip_label.text = tip_prefix + tips[_tip_order[_tip_index]]
	if tips.size() > 1 and not tip_hint.is_empty():
		tip_label.text += "\n" + tip_hint
