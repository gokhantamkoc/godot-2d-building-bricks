extends Node

const SAVE_PATH := "user://game_progress.cfg"

var current_score: int = 0
var high_score: int = 0
var current_level: int = 1
var is_game_active: bool = false
## Per-run item tally (keys, coins...), filled by Pickups with add_to_inventory. Reset on restart.
var items: Dictionary[StringName, int] = {}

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

## Adds `amount` of an item to the run tally (Pickup does this when add_to_inventory is on).
func add_item(item_id: StringName, amount: int = 1) -> void:
	items[item_id] = items.get(item_id, 0) + amount
	SignalBus.inventory_changed.emit(item_id, items[item_id])

func get_item_count(item_id: StringName) -> int:
	return items.get(item_id, 0)

func has_item(item_id: StringName, amount: int = 1) -> bool:
	return get_item_count(item_id) >= amount

## Removes `amount` if the tally has enough (doors use keys, shops spend coins). Returns success.
func spend_item(item_id: StringName, amount: int = 1) -> bool:
	if not has_item(item_id, amount):
		return false
	items[item_id] -= amount
	SignalBus.inventory_changed.emit(item_id, items[item_id])
	return true

## The run's progress, for SaveManager.
func save_state() -> Dictionary:
	var tally := {}
	for item_id: StringName in items:
		tally[str(item_id)] = items[item_id]
	return {"score": current_score, "level": current_level, "items": tally}

## Continues a saved run. The level is loaded afterwards, so its HUD reads these values in _ready.
func load_state(data: Dictionary) -> void:
	current_score = data.get("score", 0)
	current_level = data.get("level", 1)
	items.clear()
	var tally: Dictionary = data.get("items", {})
	for item_id: String in tally:
		items[StringName(item_id)] = tally[item_id]
	is_game_active = true
	get_tree().paused = false

func _on_game_started() -> void:
	current_score = 0
	current_level = 1
	for item_id: StringName in items:
		SignalBus.inventory_changed.emit(item_id, 0)
	items.clear()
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
