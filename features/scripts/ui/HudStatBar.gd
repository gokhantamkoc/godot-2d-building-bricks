class_name HudStatBar
extends Control
## A drop-in bar for one stat (health, mana, energy, or any custom name). Instance
## `scenes/ui_core/HudStatBar.tscn` anywhere inside AdvancedHud (fed from SignalBus), or above an
## enemy/boss with `source` set to its HealthComponent / StatPoolComponent (world bar).
## Smoothly follows the value, leaves a delayed damage trail, shows the value as text, and pulses
## below `warning_threshold`.
##
## Art slots (left empty; the theme's ProgressBar look is used until ArtFill.texture_progress is set):
##   ArtTrail.texture_under    background / frame behind everything
##   ArtTrail.texture_progress damage trail
##   ArtFill.texture_progress  the bar fill
##   ArtFill.texture_over      overlay (gloss, frame, notches)

enum ValueFormat { NONE, CURRENT_MAX, CURRENT, PERCENT }

## Stat this bar shows. AdvancedHud feeds &"health" from player_health_changed and any other
## name from player_stat_changed.
@export var stat: StringName = &"health"
## A HealthComponent or StatPoolComponent to follow directly (enemy / boss bars).
## Empty = values come from AdvancedHud (the player's SignalBus events).
@export var source: Node

@export_group("Value Text")
@export var value_format: ValueFormat = ValueFormat.CURRENT_MAX

@export_group("Motion")
## How fast the fill follows a change (higher = snappier, 0 = instant).
@export var smooth_speed: float = 12.0
@export var show_trail: bool = true
## Seconds the trail waits before it catches up after a loss.
@export var trail_delay: float = 0.4
## Trail catch-up speed in full bars per second.
@export var trail_speed: float = 0.8
## Tint of the theme fallback trail (art mode uses the trail texture's own colours).
@export var trail_color: Color = Color(1.0, 0.85, 0.35)

@export_group("Warning")
## Pulse when value / max is at or below this (0 = off). E.g. 0.25 for low health.
@export_range(0.0, 1.0, 0.05) var warning_threshold: float = 0.25
@export var warning_color: Color = Color(1.0, 0.25, 0.25)
## Pulses per second (roughly).
@export var warning_pulse_speed: float = 3.0

@export_group("World Bar")
## Stay hidden until the value first changes (enemy bars appear on the first hit).
@export var reveal_on_change: bool = false

var current_value: float = 0.0
var max_value: float = 1.0

var _shown: float = 0.0
var _trail: float = 0.0
var _trail_wait: float = 0.0
var _has_value: bool = false
var _pulse_time: float = 0.0
var _fill: Range
var _trail_bar: Range

@onready var _fallback_fill: ProgressBar = get_node_or_null(^"FallbackFill")
@onready var _fallback_trail: ProgressBar = get_node_or_null(^"FallbackTrail")
@onready var _art_fill: TextureProgressBar = get_node_or_null(^"ArtFill")
@onready var _art_trail: TextureProgressBar = get_node_or_null(^"ArtTrail")
@onready var _label: Label = get_node_or_null(^"ValueLabel")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var use_art := _art_fill != null and _art_fill.texture_progress != null
	for node: CanvasItem in [_art_fill, _art_trail]:
		if node:
			node.visible = use_art
	for node: CanvasItem in [_fallback_fill, _fallback_trail]:
		if node:
			node.visible = not use_art
	_fill = _art_fill if use_art else _fallback_fill
	_trail_bar = _art_trail if use_art else _fallback_trail
	if not use_art:
		if _fallback_fill:
			# The fill bar's own background would cover the trail; the trail bar draws the background.
			_fallback_fill.add_theme_stylebox_override(&"background", StyleBoxEmpty.new())
		if _fallback_trail:
			_tint_fallback_trail()
	if reveal_on_change:
		visible = false
	_connect_source()
	_apply()

func _process(delta: float) -> void:
	if not _has_value:
		return
	if smooth_speed > 0.0:
		_shown = lerpf(_shown, current_value, 1.0 - exp(-smooth_speed * delta))
		if absf(_shown - current_value) < max_value * 0.001:
			_shown = current_value
	else:
		_shown = current_value
	if _trail <= _shown:
		_trail = _shown
	elif _trail_wait > 0.0:
		_trail_wait -= delta
	else:
		_trail = maxf(_trail - trail_speed * max_value * delta, _shown)
	_pulse_time += delta
	_apply()

## Sets the bar's value. The first call (and `instant`) jumps without animation.
func set_values(current: float, maximum: float, instant: bool = false) -> void:
	var first := not _has_value
	max_value = maxf(maximum, 0.001)
	if not first and current < current_value:
		_trail_wait = trail_delay
	if not first and reveal_on_change and current != current_value:
		visible = true
	current_value = clampf(current, 0.0, max_value)
	_has_value = true
	if first or instant:
		_shown = current_value
		_trail = current_value
	_apply()

func get_ratio() -> float:
	return current_value / max_value

func _tint_fallback_trail() -> void:
	# Recolour only the trail's fill (a copy of the theme's ProgressBar fill), not its background.
	var fill_style := _fallback_trail.get_theme_stylebox(&"fill")
	if fill_style == null:
		return
	var tinted := fill_style.duplicate() as StyleBox
	if tinted is StyleBoxFlat:
		tinted.bg_color = trail_color
	elif tinted is StyleBoxTexture:
		tinted.modulate_color = trail_color
	_fallback_trail.add_theme_stylebox_override(&"fill", tinted)

func _connect_source() -> void:
	if source == null:
		return
	if source.has_signal(&"health_changed"):
		source.health_changed.connect(_on_source_changed)
		if source is HealthComponent and source.is_node_ready():
			set_values(source.current_health, source.max_health)
	elif source.has_signal(&"value_changed"):
		source.value_changed.connect(_on_pool_changed)
		if source is StatPoolComponent and source.is_node_ready():
			set_values(source.current, source.max_value)
	else:
		push_warning("HudStatBar '%s': source has no health_changed / value_changed signal" % name)

func _on_source_changed(current: float, maximum: float) -> void:
	set_values(current, maximum)

func _on_pool_changed(pool_stat: StringName, current: float, maximum: float) -> void:
	if pool_stat == stat:
		set_values(current, maximum)

func _apply() -> void:
	for bar: Range in [_fill, _trail_bar]:
		if bar:
			bar.max_value = max_value
	if _fill:
		_fill.value = _shown
		var ratio := current_value / max_value
		if warning_threshold > 0.0 and ratio <= warning_threshold and current_value > 0.0:
			var pulse := 0.5 + 0.5 * sin(_pulse_time * TAU * warning_pulse_speed)
			_set_fill_tint(Color.WHITE.lerp(warning_color, pulse))
		else:
			_set_fill_tint(Color.WHITE)
	if _trail_bar:
		# The trail bar also draws the background, so it stays visible with an empty trail.
		_trail_bar.value = _trail if show_trail else 0.0
	if _label:
		_label.visible = value_format != ValueFormat.NONE
		match value_format:
			ValueFormat.CURRENT_MAX:
				_label.text = "%d / %d" % [ceilf(current_value), roundf(max_value)]
			ValueFormat.CURRENT:
				_label.text = "%d" % ceilf(current_value)
			ValueFormat.PERCENT:
				_label.text = "%d%%" % roundi(100.0 * current_value / max_value)

func _set_fill_tint(color: Color) -> void:
	if _fill is TextureProgressBar:
		_fill.tint_progress = color  # tints only the fill art, not texture_over
	elif _fill:
		_fill.self_modulate = color  # fallback fill has no background of its own
