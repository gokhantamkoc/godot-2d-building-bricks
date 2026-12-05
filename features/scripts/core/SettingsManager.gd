extends Node

signal graphics_quality_changed(quality_level: QualityPreset)

const SETTINGS_PATH := "user://settings.cfg"

enum QualityPreset { PERFORMANCE = 0, BALANCED = 1, QUALITY = 2 }

# --- AUDIO ---
var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var dialog_volume: float = 1.0 # Optional: only shown when SettingsPanel.show_dialog_volume is on

# --- DISPLAY ---
var is_fullscreen: bool = false
var vsync_enabled: bool = true
var max_fps: int = 0 # 0 = Unlimited, or 30, 60, 120, 144

# --- GRAPHICS ---
var quality_preset: QualityPreset = QualityPreset.QUALITY
var msaa_2d: Viewport.MSAA = Viewport.MSAA_2X

func _ready() -> void:
	load_settings()
	apply_all()

# ==============================================================================
# AUDIO SETTINGS
# ==============================================================================
func set_bus_volume(bus_name: String, linear_value: float) -> void:
	var clamped := clampf(linear_value, 0.0, 1.0)
	match bus_name:
		"Master": master_volume = clamped
		"Music": music_volume = clamped
		"SFX": sfx_volume = clamped
		"Dialog": dialog_volume = clamped

	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx != -1:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))
		AudioServer.set_bus_mute(bus_idx, clamped <= 0.001)

	save_settings()

# ==============================================================================
# DISPLAY & FPS SETTINGS
# ==============================================================================
func set_fullscreen(enabled: bool) -> void:
	is_fullscreen = enabled
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)
	save_settings()

func set_vsync(enabled: bool) -> void:
	vsync_enabled = enabled
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	)
	save_settings()

func set_max_fps(fps_limit: int) -> void:
	max_fps = maxi(0, fps_limit)
	Engine.max_fps = max_fps # 0 means uncapped in Godot
	save_settings()

# ==============================================================================
# PERFORMANCE VS. QUALITY PRESETS
# ==============================================================================
func set_quality_preset(preset: QualityPreset) -> void:
	quality_preset = preset
	match preset:
		QualityPreset.PERFORMANCE:
			msaa_2d = Viewport.MSAA_DISABLED
		QualityPreset.BALANCED:
			msaa_2d = Viewport.MSAA_2X
		QualityPreset.QUALITY:
			msaa_2d = Viewport.MSAA_4X

	_apply_viewport_graphics()
	graphics_quality_changed.emit(quality_preset)
	save_settings()

func set_msaa_2d(msaa_mode: Viewport.MSAA) -> void:
	msaa_2d = msaa_mode
	_apply_viewport_graphics()
	save_settings()

func _apply_viewport_graphics() -> void:
	var root_vp := get_viewport()
	if not root_vp:
		return
	root_vp.msaa_2d = msaa_2d

# ==============================================================================
# PERSISTENCE
# ==============================================================================
func apply_all() -> void:
	set_bus_volume("Master", master_volume)
	set_bus_volume("Music", music_volume)
	set_bus_volume("SFX", sfx_volume)
	set_bus_volume("Dialog", dialog_volume)
	set_fullscreen(is_fullscreen)
	set_vsync(vsync_enabled)
	set_max_fps(max_fps)
	set_quality_preset(quality_preset)

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("audio", "dialog", dialog_volume)

	config.set_value("display", "fullscreen", is_fullscreen)
	config.set_value("display", "vsync", vsync_enabled)
	config.set_value("display", "max_fps", max_fps)

	config.set_value("graphics", "quality_preset", quality_preset)
	config.set_value("graphics", "msaa_2d", msaa_2d)
	config.save(SETTINGS_PATH)

func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		master_volume = config.get_value("audio", "master", 1.0)
		music_volume = config.get_value("audio", "music", 0.8)
		sfx_volume = config.get_value("audio", "sfx", 1.0)
		dialog_volume = config.get_value("audio", "dialog", 1.0)

		is_fullscreen = config.get_value("display", "fullscreen", false)
		vsync_enabled = config.get_value("display", "vsync", true)
		max_fps = config.get_value("display", "max_fps", 0)

		quality_preset = config.get_value("graphics", "quality_preset", QualityPreset.QUALITY)
		msaa_2d = config.get_value("graphics", "msaa_2d", Viewport.MSAA_2X)
