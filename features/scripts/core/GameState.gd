extends Node

const SAVE_PATH := "user://game_progress.cfg"

var current_score: int = 0
var high_score: int = 0
var current_level: int = 1
var is_game_active: bool = false

func _ready() -> void:
	# Allow GameState to listen for Pause inputs even while the SceneTree is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_high_score()

	SignalBus.game_started.connect(_on_game_started)
	SignalBus.score_changed.connect(_on_score_changed)
	SignalBus.player_died.connect(_on_player_died)
	SignalBus.level_completed.connect(_on_level_completed)
	SignalBus.restart_requested.connect(restart_current_scene)

func _unhandled_input(event: InputEvent) -> void:
	if is_game_active and not SceneLoader.is_loading and event.is_action_pressed("ui_cancel"):
		toggle_pause()

func toggle_pause() -> void:
	var new_pause_state := not get_tree().paused
	get_tree().paused = new_pause_state
	SignalBus.game_paused.emit(new_pause_state)

func add_score(amount: int) -> void:
	current_score += amount
	if current_score > high_score:
		high_score = current_score
		_save_high_score()
	SignalBus.score_changed.emit(current_score, amount)

## Restarts the run from scratch: score and level reset (via game_started), then the scene reloads.
## Used by both PauseOverlay (Restart) and GameOverOverlay (Retry).
func restart_current_scene() -> void:
	SignalBus.game_started.emit()
	get_tree().reload_current_scene()

func _on_game_started() -> void:
	current_score = 0
	current_level = 1
	is_game_active = true
	get_tree().paused = false
	SignalBus.score_changed.emit(current_score, 0)

func _on_score_changed(new_score: int, _delta: int) -> void:
	current_score = new_score
	if current_score > high_score:
		high_score = current_score
		_save_high_score()

func _on_player_died() -> void:
	is_game_active = false
	SignalBus.game_over.emit(current_score)

func _on_level_completed(level_index: int) -> void:
	current_level = level_index + 1

func _save_high_score() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "high_score", high_score)
	config.save(SAVE_PATH)

func _load_high_score() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high_score = config.get_value("progress", "high_score", 0)
