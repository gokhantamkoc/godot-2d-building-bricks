class_name GameOverOverlay
extends Control

## What the player can do after dying, once this run has been saved (or loaded). Without a save there is
## only Retry, which starts over.
enum AfterDeath {
	LOAD_LAST_SAVE, ## Back to the last checkpoint or save.
	BOTH,           ## Load the last save, or start over.
	RESTART,        ## Always start over (arcade, roguelike).
}

@export var after_death: AfterDeath = AfterDeath.LOAD_LAST_SAVE
@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui_core/MainMenu.tscn"

@export_group("UI Controls")
@export var final_score_label: Label
@export var high_score_label: Label
@export var load_save_button: Button
@export var retry_button: Button
@export var main_menu_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	SignalBus.game_over.connect(_on_game_over)

	if load_save_button:
		load_save_button.text = "Load Last Save"
		load_save_button.pressed.connect(func() -> void: SaveManager.load_game(SaveManager.current_slot))
	if retry_button:
		retry_button.text = "Retry"
		retry_button.pressed.connect(_on_retry_pressed)
	if main_menu_button:
		main_menu_button.text = "Main Menu"
		main_menu_button.pressed.connect(_on_main_menu_pressed)

func _on_game_over(final_score: int) -> void:
	if final_score_label:
		final_score_label.text = "Score: %d" % final_score
	if high_score_label:
		high_score_label.text = "Best: %d" % GameState.high_score

	var can_load := load_save_button != null and after_death != AfterDeath.RESTART and SaveManager.has_run_save()
	if load_save_button:
		load_save_button.visible = can_load
	if retry_button:
		retry_button.visible = not can_load or after_death == AfterDeath.BOTH
		retry_button.text = "Restart" if can_load else "Retry"

	show()
	if can_load:
		load_save_button.grab_focus()
	elif retry_button:
		retry_button.grab_focus()

func _on_retry_pressed() -> void:
	# GameState.restart_current_scene() resets score/level and reloads the scene
	SignalBus.restart_requested.emit()

func _on_main_menu_pressed() -> void:
	SceneLoader.change_scene(main_menu_scene_path)
