class_name MainMenu
extends Control

@export_file("*.tscn") var gameplay_scene_path: String = "res://scenes/generated/Main.tscn"

@export_group("UI Controls")
@export var play_button: Button
@export var settings_button: Button
@export var quit_button: Button
@export var high_score_label: Label
@export var settings_panel: Control
## The menu's own button column; hidden while the settings panel is open so the two never overlap.
@export var menu_column: Control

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

	if play_button:
		play_button.text = "Play!"
		play_button.pressed.connect(_on_play_pressed)
		play_button.grab_focus()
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
	SignalBus.game_started.emit()
	SceneLoader.change_scene(gameplay_scene_path)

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
