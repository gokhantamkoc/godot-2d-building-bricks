class_name MainMenu
extends Control

@export_file("*.tscn") var gameplay_scene_path: String = "res://scenes/generated/Main.tscn"

@export_group("UI Controls")
## Loads the newest save. Hidden until there is one.
@export var continue_button: Button
@export var play_button: Button
## Opens the slot panel. Hidden unless SaveConfig.tres has several slots and one of them is used.
@export var load_button: Button
@export var settings_button: Button
@export var quit_button: Button
@export var high_score_label: Label
@export var settings_panel: Control
@export var save_slot_panel: SaveSlotPanel
## The menu's own button column; hidden while the settings panel is open so the two never overlap.
@export var menu_column: Control

var _is_asking_overwrite: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	GameState.is_game_active = false

	if high_score_label:
		high_score_label.text = "High Score: %d" % GameState.high_score

	if settings_panel:
		settings_panel.hide()
		if settings_panel.has_signal("closed"):
			settings_panel.closed.connect(_on_settings_closed)

	if continue_button:
		continue_button.text = "Continue"
		continue_button.pressed.connect(func() -> void: SaveManager.load_game(SaveManager.get_latest_slot()))
	if play_button:
		play_button.pressed.connect(_on_play_pressed)
		play_button.focus_exited.connect(_update_save_buttons)
	if load_button:
		load_button.text = "Load Game"
		load_button.pressed.connect(_open_slot_panel.bind(false))
	if save_slot_panel:
		save_slot_panel.hide()
		save_slot_panel.closed.connect(_on_slot_panel_closed)
		save_slot_panel.new_game_requested.connect(_start_new_game)
	_update_save_buttons()
	_focus_first_button()
	if settings_button:
		settings_button.text = "Settings"
		settings_button.pressed.connect(_on_settings_pressed)
	if quit_button:
		quit_button.text = "Quit"
		quit_button.pressed.connect(_on_quit_pressed)
		# Hide Quit button automatically on Web builds
		if OS.has_feature("web"):
			quit_button.hide()

func _on_play_pressed() -> void:
	if not SaveManager.has_any_save():
		_start_new_game(1)
	elif SaveManager.config.slot_count > 1 and save_slot_panel:
		_open_slot_panel(true)
	elif _is_asking_overwrite:
		_start_new_game(1)
	else:
		# The only slot is in use: the new game would replace it with its first save.
		_is_asking_overwrite = true
		play_button.text = "Overwrite Save?"

func _start_new_game(slot: int) -> void:
	SaveManager.current_slot = slot
	SignalBus.game_started.emit()
	SceneLoader.change_scene(gameplay_scene_path)

func _update_save_buttons() -> void:
	var has_save := SaveManager.has_any_save()
	_is_asking_overwrite = false
	if continue_button:
		continue_button.visible = has_save
	if play_button:
		play_button.text = "New Game" if has_save else "Play!"
	if load_button:
		load_button.visible = has_save and SaveManager.config.slot_count > 1

func _focus_first_button() -> void:
	if continue_button and continue_button.visible:
		continue_button.grab_focus()
	elif play_button:
		play_button.grab_focus()

func _open_slot_panel(for_new_game: bool) -> void:
	if save_slot_panel:
		if menu_column:
			menu_column.hide()
		save_slot_panel.open(for_new_game)

func _on_slot_panel_closed() -> void:
	if menu_column:
		menu_column.show()
	_update_save_buttons() # the last save may have been deleted
	_focus_first_button()

func _on_settings_pressed() -> void:
	if settings_panel:
		if menu_column:
			menu_column.hide()
		settings_panel.show()

func _on_settings_closed() -> void:
	if menu_column:
		menu_column.show()
	if settings_button:
		settings_button.grab_focus()

func _on_quit_pressed() -> void:
	get_tree().quit()
