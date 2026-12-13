class_name PauseOverlay
extends Control

@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui_core/MainMenu.tscn"

## Lets the player save at any time. Off for games that save by themselves or only at checkpoints.
@export var show_save_button: bool = false

@export_group("UI Controls")
@export var resume_button: Button
@export var restart_button: Button
@export var save_button: Button
@export var settings_button: Button
@export var main_menu_button: Button
@export var settings_panel: Control
## The menu's own button column; hidden while the settings panel is open so the two never overlap.
@export var menu_column: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	SignalBus.game_paused.connect(_on_game_paused)

	if settings_panel:
		settings_panel.hide()
		if settings_panel.has_signal("closed"):
			settings_panel.closed.connect(_on_settings_closed)

	if resume_button:
		resume_button.text = "Resume"
		resume_button.pressed.connect(GameState.toggle_pause)
	if restart_button:
		restart_button.text = "Restart"
		restart_button.pressed.connect(SignalBus.restart_requested.emit)
	if save_button:
		save_button.visible = show_save_button
		save_button.pressed.connect(_on_save_pressed)
	if settings_button:
		settings_button.text = "Settings"
		settings_button.pressed.connect(_on_settings_pressed)
	if main_menu_button:
		main_menu_button.text = "Main Menu"
		main_menu_button.pressed.connect(_on_main_menu_pressed)

func _on_game_paused(is_paused: bool) -> void:
	visible = is_paused
	if is_paused:
		if save_button:
			save_button.text = "Save Game"
			save_button.disabled = not SaveManager.can_save()
		if settings_panel:
			settings_panel.hide()
		if menu_column:
			menu_column.show()
		if resume_button:
			resume_button.grab_focus()

func _on_save_pressed() -> void:
	save_button.text = "Saved" if SaveManager.save_game() else "Saving Failed"

func _on_settings_pressed() -> void:
	if settings_panel:
		if menu_column:
			menu_column.hide()
		settings_panel.show()

func _on_settings_closed() -> void:
	if menu_column:
		menu_column.show()
	if resume_button:
		resume_button.grab_focus()

func _on_main_menu_pressed() -> void:
	SceneLoader.change_scene(main_menu_scene_path)
