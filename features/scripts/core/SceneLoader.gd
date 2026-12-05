extends Node
## Scene transitions through a lightweight loading screen (Autoload).
##
##   SceneLoader.change_scene("res://scenes/generated/Main.tscn")
##   SceneLoader.change_scene(level_path, ["res://enemies/Boss.tscn"])   # preload things spawned later
##   var boss_scene: PackedScene = SceneLoader.get_resource("res://enemies/Boss.tscn")
##
## Built to keep hardware pressure low:
##   - the old scene is freed BEFORE loading starts, so two levels never sit in RAM together;
##   - loading runs on a background thread (ResourceLoader.load_threaded_request) with real progress;
##   - the loading screen is plain Controls (no shaders/particles) and the frame rate is capped while it shows;
##   - the loading screen itself is instanced only for the transition and freed afterwards.
## Look, tips and timing are configured on res://scenes/ui_core/LoadingScreen.tscn (or the scene in loading_screen_path).

const LOADING_SCREEN_PATH := "res://scenes/ui_core/LoadingScreen.tscn"
const LAYER := 128 # above every gameplay / UI CanvasLayer

## Loading screen used by the next transitions. Point it at another scene (an inherited LoadingScreen.tscn
## with its own images/tips) to change the look, e.g. per chapter or in a test.
var loading_screen_path: String = LOADING_SCREEN_PATH

## True while a transition is running (new change_scene() calls are ignored meanwhile).
var is_loading: bool = false

var _canvas: CanvasLayer
var _cache: Dictionary[String, Resource] = {} # extra resources kept alive until the next transition

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = CanvasLayer.new()
	_canvas.name = "LoadingLayer"
	_canvas.layer = LAYER
	add_child(_canvas)

## Frees the current scene, shows the loading screen, loads `scene_path` (plus `extra_resources`)
## on a background thread, then switches to it.
func change_scene(scene_path: String, extra_resources: PackedStringArray = PackedStringArray()) -> void:
	if is_loading:
		return
	is_loading = true # GameState ignores the pause key while this is true
	get_tree().paused = false

	var screen: LoadingScreen = load(loading_screen_path).instantiate()
	_canvas.add_child(screen)
	SignalBus.loading_started.emit(scene_path)
	if screen.loading_max_fps > 0 and (Engine.max_fps == 0 or Engine.max_fps > screen.loading_max_fps):
		Engine.max_fps = screen.loading_max_fps
	await get_tree().process_frame # draw the loading screen first

	# Release the old scene and the previous extras before loading anything new.
	get_tree().unload_current_scene()
	_cache.clear()
	await get_tree().process_frame

	var paths: PackedStringArray = [scene_path]
	paths.append_array(extra_resources)
	for path in paths:
		var err := ResourceLoader.load_threaded_request(path)
		if err != OK:
			_fail(screen, path)
			return

	var started := Time.get_ticks_msec()
	while true:
		var progress_sum := 0.0
		var all_loaded := true
		for path in paths:
			var progress := []
			match ResourceLoader.load_threaded_get_status(path, progress):
				ResourceLoader.THREAD_LOAD_LOADED:
					progress_sum += 1.0
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					progress_sum += progress[0] if not progress.is_empty() else 0.0
					all_loaded = false
				_:
					_fail(screen, path)
					return
		screen.set_progress(progress_sum / paths.size())
		var elapsed := (Time.get_ticks_msec() - started) / 1000.0
		if all_loaded and elapsed >= screen.minimum_display_time:
			break
		await get_tree().process_frame

	var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
	for i in range(1, paths.size()):
		_cache[paths[i]] = ResourceLoader.load_threaded_get(paths[i])
	screen.set_progress(1.0)

	if screen.wait_for_input:
		await screen.wait_for_continue()

	Engine.max_fps = SettingsManager.max_fps
	get_tree().change_scene_to_packed(packed)
	await get_tree().scene_changed
	screen.queue_free()
	is_loading = false
	SignalBus.loading_finished.emit(scene_path)

## An extra resource preloaded by the last change_scene() call (null if it was not requested).
func get_resource(path: String) -> Resource:
	return _cache.get(path)

func _fail(screen: LoadingScreen, path: String) -> void:
	push_error("SceneLoader: failed to load '%s'." % path)
	screen.show_error("Could not load %s" % path.get_file())
	Engine.max_fps = SettingsManager.max_fps
	is_loading = false
