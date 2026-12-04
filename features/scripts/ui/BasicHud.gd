class_name BasicHud
extends Control

@export var level_label: Label
@export var score_label: Label
@export var high_score_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Allow mouse clicks to pass through empty HUD areas
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	SignalBus.score_changed.connect(_on_score_changed)
	SignalBus.level_completed.connect(_on_level_completed)
	SignalBus.game_started.connect(_refresh_all)

	_refresh_all()

func _refresh_all() -> void:
	_update_level(GameState.current_level)
	_update_score(GameState.current_score)

func _on_score_changed(new_score: int, _delta: int) -> void:
	_update_score(new_score)

func _on_level_completed(_completed_level: int) -> void:
	# GameState increments current_level when level_completed fires
	call_deferred("_sync_level")

func _sync_level() -> void:
	_update_level(GameState.current_level)

func _update_level(lvl: int) -> void:
	if level_label:
		level_label.text = "Level: %d" % lvl

func _update_score(score: int) -> void:
	if score_label:
		score_label.text = "Score: %d" % score
	if high_score_label:
		high_score_label.text = "Best: %d" % GameState.high_score
