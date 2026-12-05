class_name SettingsPanel
extends Control

signal closed

const FPS_CHOICES: Array[int] = [0, 30, 60, 120, 144] # 0 = Unlimited

@export_group("Audio Controls")
@export var master_slider: HSlider
@export var music_slider: HSlider
@export var sfx_slider: HSlider
## Optional: enable for games with voiced dialog (controls the "Dialog" bus).
@export var show_dialog_volume: bool = false:
	set(value):
		show_dialog_volume = value
		_apply_dialog_visibility()
@export var dialog_slider: HSlider

@export_group("Display & FPS Controls")
@export var fullscreen_check: CheckButton
@export var vsync_check: CheckButton
@export var fps_option: OptionButton

@export_group("Graphics Controls")
@export var quality_option: OptionButton
@export var msaa_option: OptionButton

@export_group("Navigation")
@export var close_button: Button

func _ready() -> void:
	# Ensure UI stays interactive when opened from PauseOverlay
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_dropdowns()
	_sync_ui_from_manager()
	_connect_signals()
	visibility_changed.connect(_on_visibility_changed)

## The menu that opened the panel hides its buttons, so focus moves here for keyboard and gamepad.
func _on_visibility_changed() -> void:
	if is_visible_in_tree() and master_slider:
		master_slider.grab_focus()

func _populate_dropdowns() -> void:
	if fps_option:
		fps_option.clear()
		for fps in FPS_CHOICES:
			fps_option.add_item("Unlimited" if fps == 0 else "%d FPS" % fps, fps)

	if quality_option:
		quality_option.clear()
		quality_option.add_item("Performance", SettingsManager.QualityPreset.PERFORMANCE)
		quality_option.add_item("Balanced", SettingsManager.QualityPreset.BALANCED)
		quality_option.add_item("Quality", SettingsManager.QualityPreset.QUALITY)

	if msaa_option:
		msaa_option.clear()
		msaa_option.add_item("Off", Viewport.MSAA_DISABLED)
		msaa_option.add_item("2x MSAA", Viewport.MSAA_2X)
		msaa_option.add_item("4x MSAA", Viewport.MSAA_4X)

func _sync_ui_from_manager() -> void:
	if master_slider:
		master_slider.set_value_no_signal(SettingsManager.master_volume)
	if music_slider:
		music_slider.set_value_no_signal(SettingsManager.music_volume)
	if sfx_slider:
		sfx_slider.set_value_no_signal(SettingsManager.sfx_volume)
	_apply_dialog_visibility()
	if dialog_slider:
		dialog_slider.set_value_no_signal(SettingsManager.dialog_volume)

	if fullscreen_check:
		fullscreen_check.set_pressed_no_signal(SettingsManager.is_fullscreen)
	if vsync_check:
		vsync_check.set_pressed_no_signal(SettingsManager.vsync_enabled)

	if fps_option:
		var idx := fps_option.get_item_index(SettingsManager.max_fps)
		fps_option.select(idx if idx != -1 else 0)

	if quality_option:
		var q_idx := quality_option.get_item_index(SettingsManager.quality_preset)
		quality_option.select(q_idx if q_idx != -1 else 2)

	if msaa_option:
		var m_idx := msaa_option.get_item_index(SettingsManager.msaa_2d)
		msaa_option.select(m_idx if m_idx != -1 else 1)

## Shows or hides the Dialog volume setting: its whole labelled row when it sits in one (HBoxContainer).
func _apply_dialog_visibility() -> void:
	if dialog_slider == null:
		return
	var row := dialog_slider.get_parent() as HBoxContainer
	if row:
		row.visible = show_dialog_volume
	else:
		dialog_slider.visible = show_dialog_volume

func _on_graphics_quality_changed(preset: SettingsManager.QualityPreset) -> void:
	if quality_option:
		quality_option.select(quality_option.get_item_index(preset))
	if msaa_option:
		msaa_option.select(msaa_option.get_item_index(SettingsManager.msaa_2d))

func _connect_signals() -> void:
	# Listen to SettingsManager so Quality & MSAA dropdowns stay synced automatically
	SettingsManager.graphics_quality_changed.connect(_on_graphics_quality_changed)

	if master_slider:
		master_slider.value_changed.connect(func(val: float): SettingsManager.set_bus_volume("Master", val))
	if music_slider:
		music_slider.value_changed.connect(func(val: float): SettingsManager.set_bus_volume("Music", val))
	if sfx_slider:
		sfx_slider.value_changed.connect(func(val: float): SettingsManager.set_bus_volume("SFX", val))
	if dialog_slider:
		dialog_slider.value_changed.connect(func(val: float): SettingsManager.set_bus_volume("Dialog", val))

	if fullscreen_check:
		fullscreen_check.toggled.connect(SettingsManager.set_fullscreen)
	if vsync_check:
		vsync_check.toggled.connect(SettingsManager.set_vsync)

	if fps_option:
		fps_option.item_selected.connect(func(idx: int):
			SettingsManager.set_max_fps(fps_option.get_item_id(idx))
		)

	if quality_option:
		quality_option.item_selected.connect(func(idx: int):
			var preset := quality_option.get_item_id(idx) as SettingsManager.QualityPreset
			SettingsManager.set_quality_preset(preset)
			# Sync MSAA dropdown since QualityPreset updates MSAA automatically
			if msaa_option:
				msaa_option.select(msaa_option.get_item_index(SettingsManager.msaa_2d))
		)

	if msaa_option:
		msaa_option.item_selected.connect(func(idx: int):
			SettingsManager.set_msaa_2d(msaa_option.get_item_id(idx) as Viewport.MSAA)
		)

	if close_button:
		close_button.pressed.connect(_on_close_pressed)

func _on_close_pressed() -> void:
	hide()
	closed.emit()
