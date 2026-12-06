class_name HudStatusEntry
extends Control
## One buff/debuff in a HudStatusRow (scene: `scenes/ui_core/HudStatusEntry.tscn`).
## Shows the icon, name, stack count and remaining time according to the row's display mode.
## Art slots (left empty): Frame.texture_frame (ArtPanel), IconBox/Sweep.texture_progress
## (radial cooldown sweep over the icon). The icon itself comes with SignalBus.status_applied.

var status_id: StringName
var display_name: String
var duration: float = 0.0   # 0 = until removed
var remaining: float = 0.0
var stacks: int = 1
var is_debuff: bool = false

var _mode: int = HudStatusRow.DisplayMode.ICON_AND_LABEL

@onready var _icon_box: Control = %IconBox
@onready var _icon: TextureRect = %Icon
@onready var _sweep: TextureProgressBar = %Sweep
@onready var _icon_time: Label = %IconTime
@onready var _stacks_label: Label = %Stacks
@onready var _texts: Control = %Texts
@onready var _name_label: Label = %NameLabel
@onready var _time_label: Label = %TimeLabel

func setup(id: StringName, status_name: String, icon: Texture2D, seconds: float, stack_count: int,
		debuff: bool, mode: int, name_color: Color) -> void:
	status_id = id
	display_name = status_name
	is_debuff = debuff
	_icon.texture = icon
	_name_label.self_modulate = name_color
	_mode = mode
	if icon == null:
		_mode = HudStatusRow.DisplayMode.LABEL  # empty icon slot: no blank box, still readable
	var with_icon := _mode != HudStatusRow.DisplayMode.LABEL
	_icon_box.visible = with_icon
	_texts.visible = _mode != HudStatusRow.DisplayMode.ICON
	_icon_time.visible = _mode == HudStatusRow.DisplayMode.ICON
	refresh(seconds, stack_count)

## Re-application: restarts the timer and sets the stack count.
func refresh(seconds: float, stack_count: int) -> void:
	duration = maxf(seconds, 0.0)
	remaining = duration
	stacks = maxi(stack_count, 1)
	_update_texts()

## Counts down; returns false once a timed status has expired.
func tick(delta: float) -> bool:
	if duration <= 0.0:
		return true
	remaining -= delta
	_update_texts()
	return remaining > 0.0

func _update_texts() -> void:
	var show_stacks := stacks > 1
	_stacks_label.visible = show_stacks and _icon_box.visible
	_stacks_label.text = "x%d" % stacks
	_name_label.text = display_name
	if show_stacks and not _icon_box.visible:
		_name_label.text += "  x%d" % stacks
	var time_text := format_time(remaining) if duration > 0.0 else ""
	_time_label.text = time_text
	_time_label.visible = time_text != ""
	_icon_time.text = time_text
	_sweep.max_value = 1.0
	_sweep.value = remaining / duration if duration > 0.0 else 0.0

static func format_time(seconds: float) -> String:
	if seconds >= 60.0:
		var whole := ceili(seconds)
		return "%d:%02d" % [whole / 60, whole % 60]
	if seconds >= 10.0:
		return "%ds" % ceili(seconds)
	return "%.1fs" % maxf(seconds, 0.0)
