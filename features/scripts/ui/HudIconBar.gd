class_name HudIconBar
extends HBoxContainer
## A stat shown as a row of icons (hearts, lives, shields): one icon per `units_per_icon`,
## full / empty texture per slot, and a pop on the icon that changed. Drop it anywhere inside
## AdvancedHud (fed from SignalBus like HudStatBar) or set `source` to a HealthComponent /
## StatPoolComponent. Until `icon_full` is set it shows the value as text ("2 / 3").

@export var stat: StringName = &"health"
## A HealthComponent or StatPoolComponent to follow directly. Empty = fed by AdvancedHud.
@export var source: Node

@export_group("Icons")
## Art slots (left empty in the template).
@export var icon_full: Texture2D
@export var icon_empty: Texture2D
## Value one icon stands for (e.g. 1 heart = 1 hp, or 20 hp per heart).
@export var units_per_icon: float = 1.0
@export var icon_size: Vector2 = Vector2(32, 32)

@export_group("Feel")
## Scale punch of an icon that fills or empties (1 = off).
@export var pop_scale: float = 1.5

var current_value: float = 0.0
var max_value: float = 0.0

var _filled: int = -1
var _fallback: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if source and source.has_signal(&"health_changed"):
		source.health_changed.connect(set_values)
	elif source and source.has_signal(&"value_changed"):
		source.value_changed.connect(func(_s: StringName, c: float, m: float) -> void: set_values(c, m))

## Shows `current` of `max_value_in` (icons are rebuilt when the max changes).
func set_values(current: float, max_value_in: float) -> void:
	current_value = current
	var max_changed := not is_equal_approx(max_value_in, max_value)
	max_value = max_value_in
	if icon_full == null:
		_show_text()
		return
	var slots := ceili(max_value / maxf(units_per_icon, 0.001))
	if max_changed or get_child_count() != slots:
		_rebuild(slots)
	var filled := ceili(current_value / maxf(units_per_icon, 0.001) - 0.001)
	for i in get_child_count():
		var icon := get_child(i) as TextureRect
		icon.texture = icon_full if i < filled else icon_empty
		var changed := _filled >= 0 and ((i < filled) != (i < _filled))
		if changed and pop_scale != 1.0:
			_pop(icon)
	_filled = filled

func _rebuild(slots: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_fallback = null
	for i in slots:
		var icon := TextureRect.new()
		icon.custom_minimum_size = icon_size
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
	_filled = -1

func _show_text() -> void:
	if _fallback == null:
		for child in get_children():
			child.queue_free()
		_fallback = Label.new()
		add_child(_fallback)
	_fallback.text = "%d / %d" % [roundi(current_value), roundi(max_value)]

func _pop(icon: Control) -> void:
	icon.pivot_offset = icon_size / 2.0
	icon.scale = Vector2.ONE * pop_scale
	create_tween().tween_property(icon, ^"scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
