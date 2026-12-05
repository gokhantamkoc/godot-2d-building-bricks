extends Control
## LOADING SCREEN EYE TEST + BLUEPRINT for SceneLoader / LoadingScreen.
##
## Run this scene (F6) and press 1 or 2: the scene reloads itself through SceneLoader, so you see the
## loading screen every time and come back here with the timing of the last load.
## How it is wired:
##   LoadingTestScreen.tscn  inherited from res://scenes/ui_core/LoadingScreen.tscn; only adds a sample
##                           background and test tips. Edit it in the Inspector to try wait_for_input,
##                           minimum_display_time, tips, loading_max_fps.
##   This script             points SceneLoader.loading_screen_path at it while the test runs, then calls
##                           SceneLoader.change_scene(path, extra_resources), exactly as a game would.

const TEST_SCREEN := "res://tests/loading/LoadingTestScreen.tscn"
const SAMPLES_ROOT := "res://tests/"

const HELP := """LOADING SCREEN EYE TEST   (each key loads this same scene again through the core SceneLoader)
1  SceneLoader.change_scene(scene_file_path)
2  SceneLoader.change_scene(scene_file_path, samples)   samples = every asset under res://tests/
On the loading screen: Left / Right = browse tips.
Look, tips and timing: edit tests/loading/LoadingTestScreen.tscn in the Inspector
(backgrounds, tips, minimum_display_time, wait_for_input, loading_max_fps)."""

static var _started_at: int = 0
static var _last_extras: int = 0

@onready var _help: Label = %Help
@onready var _status: Label = %Status

func _ready() -> void:
	SceneLoader.loading_screen_path = TEST_SCREEN
	SignalBus.loading_finished.connect(_on_loading_finished)
	_help.text = HELP
	_status.text = "Press 1 or 2."

func _exit_tree() -> void:
	# Leave the template's default loading screen for every other scene.
	SceneLoader.loading_screen_path = SceneLoader.LOADING_SCREEN_PATH

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_1: _reload(PackedStringArray())
		KEY_2: _reload(_collect_samples(SAMPLES_ROOT))

func _reload(extras: PackedStringArray) -> void:
	_started_at = Time.get_ticks_msec()
	_last_extras = extras.size()
	# THE CORE FEATURE: this is the one call a game makes to change scenes (here: back into this test).
	SceneLoader.change_scene(scene_file_path, extras)

func _on_loading_finished(_path: String) -> void:
	_status.text = "Last load: %.2f s, %d extra resources (kept in SceneLoader.get_resource until the next load)." \
		% [(Time.get_ticks_msec() - _started_at) / 1000.0, _last_extras]

## Every imported asset (image, sound, music) below `dir`.
func _collect_samples(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".import"):
			found.append(dir.path_join(file.trim_suffix(".import")))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_collect_samples(dir.path_join(sub)))
	return found
