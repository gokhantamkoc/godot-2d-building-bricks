extends Node
## Saves and loads the whole run (Autoload): progress, player, and the state of every level visited.
##
##   SaveManager.save_game()                 # into the slot being played
##   SaveManager.load_game(slot)             # changes to the saved level and restores it
##
## Objects take part through a `Saveable` node. Saves are usually triggered by nodes you attach:
## Checkpoint, TimedAutosave, LevelAutosave, or the Save button of PauseOverlay.
## Leaving a level through SceneLoader also remembers it (in memory), so coming back finds it as it was.
## Settings (slots, file format) are in SaveConfig.tres.

const CONFIG_PATH := "res://features/scripts/core/SaveConfig.tres"
const VERSION := 1
const BINARY_MAGIC := "BRKS"
const ENCRYPTED_MAGIC := "GDEC" # written by Godot itself

var config: SaveConfig = load(CONFIG_PATH)
## Folder of the save files. Test scenes use their own.
var save_dir: String = "user://saves"
## The slot being played (1 = first). The main menu sets it for a new game.
var current_slot: int = 1
## Seconds played in this run, without pauses.
var play_time: float = 0.0

var _levels: Dictionary = {}  # scene path -> {"objects": {id: state}, "gone": [ids], "spawned": [states]}
var _players: Dictionary = {} # node name -> state, taken along from level to level
var _has_run_save: bool = false

var _level_id: int = 0        # instance id of the running level
var _placed: Dictionary = {}  # ids of the objects that belong to the running level's scene
var _is_restoring: bool = false
var _loading_slot: int = 0    # load_game() is on its way to this slot's level, 0 = no
var _save_on_arrival: bool = false
var _loaded_at_frame: int = -1000

func _ready() -> void:
	SignalBus.game_started.connect(_forget_run)
	SignalBus.loading_started.connect(_on_loading_started)
	SignalBus.loading_finished.connect(_on_loading_finished)
	get_tree().scene_changed.connect(_on_scene_changed)

# Pausable like the game, so menus and pauses do not count.
func _process(delta: float) -> void:
	if GameState.is_game_active and not SceneLoader.is_loading:
		play_time += delta

# ==============================================================================
# PUBLIC API
# ==============================================================================
## False in menus, while loading, and once the player is dead.
func can_save() -> bool:
	if not GameState.is_game_active or SceneLoader.is_loading or _is_restoring or _loading_slot > 0:
		return false
	var level := get_tree().current_scene
	if level == null or level.scene_file_path == "":
		return false
	for saveable in _get_saveables(level):
		if saveable.is_carried() and saveable.is_gone():
			return false
	return true

## Writes the run into the current slot. `player_position` = where the player stands after loading,
## when that should not be where it is now (Checkpoint). Returns whether it was saved.
func save_game(player_position: Vector2 = Vector2.INF) -> bool:
	if not can_save():
		return false
	var level := get_tree().current_scene
	_capture(level, player_position)
	var data := {
		"version": VERSION,
		"info": {
			"level": GameState.current_level,
			"play_time": play_time,
			"saved_at": int(Time.get_unix_time_from_system()),
		},
		"scene": level.scene_file_path,
		"game": GameState.save_state(),
		"players": _players,
		"levels": _levels,
	}
	if not _write(current_slot, data):
		return false
	_has_run_save = true
	SignalBus.game_saved.emit(current_slot)
	return true

## Replaces the running game by the one saved in `slot`. Returns false when there is nothing to load.
func load_game(slot: int) -> bool:
	if SceneLoader.is_loading or _loading_slot > 0:
		return false
	var data := _read(slot)
	var scene: String = data.get("scene", "")
	# Only scenes of the game itself: a save file must not be able to run anything else.
	if not scene.begins_with("res://") or not ResourceLoader.exists(scene, "PackedScene"):
		if not data.is_empty():
			push_error("SaveManager: slot %d was saved in \"%s\", which does not exist." % [slot, scene])
		return false
	_levels = data.get("levels", {})
	_players = data.get("players", {})
	play_time = data["info"].get("play_time", 0.0)
	current_slot = slot
	_has_run_save = true
	_save_on_arrival = false
	_loading_slot = slot
	GameState.load_state(data.get("game", {}))
	var level := get_tree().current_scene
	if level != null and level.scene_file_path == scene:
		get_tree().reload_current_scene() # back to the last checkpoint without a loading screen
	else:
		SceneLoader.change_scene(scene)
	return true

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(_get_path(slot)) or FileAccess.file_exists(_get_path(slot) + ".bak")

func has_any_save() -> bool:
	return get_latest_slot() > 0

## The running game was saved or loaded in this slot, so there is a point to return to.
## False after starting a new game, even if the slot still holds an older one.
func has_run_save() -> bool:
	return _has_run_save and has_save(current_slot)

## {"level": int, "play_time": seconds, "saved_at": unix time}, or {} for an empty or damaged slot.
func get_slot_info(slot: int) -> Dictionary:
	return _read(slot).get("info", {})

## The slot saved last, 0 = there is none.
func get_latest_slot() -> int:
	var latest := 0
	var latest_time := -1
	for slot in range(1, config.slot_count + 1):
		var info := get_slot_info(slot)
		if not info.is_empty() and info.get("saved_at", 0) > latest_time:
			latest = slot
			latest_time = info.get("saved_at", 0)
	return latest

func delete_save(slot: int) -> void:
	for path: String in [_get_path(slot), _get_path(slot) + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if slot == current_slot:
		_has_run_save = false

## Saves once the next level is ready (LevelAutosave). Forgotten if a menu comes instead.
func save_on_arrival() -> void:
	_save_on_arrival = true

## True in the first moments after a load: the player may be standing in a Checkpoint.
func just_loaded() -> bool:
	return Engine.get_physics_frames() - _loaded_at_frame < 10

# ==============================================================================
# LEVELS
# ==============================================================================
## Called by every Saveable when it enters the game.
func register(saveable: Saveable) -> void:
	var level := _get_level(saveable)
	if level.get_instance_id() != _level_id:
		_begin_level(level)
	var root := _find_spawned_root(saveable.target, level)
	if root == null:
		saveable.id = str(level.get_path_to(saveable.target))
		if not saveable.is_carried():
			_placed[saveable.id] = true
		return
	if root != saveable.target or root.scene_file_path == "":
		push_warning("SaveManager: %s was added by code and cannot be saved. Only the root of a spawned scene can have a Saveable." % saveable.target.name)
		return
	saveable.is_spawned = true
	# Automatic names (@Slime@12) start over in every session and would clash with restored objects.
	if root.name.begins_with("@"):
		root.name = "%s_%08x" % [root.scene_file_path.get_file().get_basename(), randi()]
	saveable.id = root.name

func _begin_level(level: Node) -> void:
	_level_id = level.get_instance_id()
	_placed = {}
	_is_restoring = true
	if level.is_node_ready():
		_restore_states(level)
	else:
		level.ready.connect(_restore_states.bind(level), CONNECT_ONE_SHOT)

# Levels without any Saveable of their own.
func _on_scene_changed() -> void:
	var level := get_tree().current_scene
	if level != null and level.get_instance_id() != _level_id:
		_begin_level(level)

## First step, right after the level's _ready: deferred calls of the bricks (first HUD update, maze
## generation, first state) already see the restored values.
func _restore_states(level: Node) -> void:
	_restore_objects.call_deferred(level)
	var saved := _get_saved(level)
	var gone := {}
	for id: String in saved["gone"]:
		gone[id] = true
	for saveable in _get_saveables(level):
		if saveable.is_carried():
			if _players.has(str(saveable.target.name)):
				saveable.load_state(_players[str(saveable.target.name)])
		elif saveable.is_spawned:
			continue
		elif gone.has(saveable.id) and saveable.remember_gone:
			saveable.target.queue_free()
		elif saved["objects"].has(saveable.id):
			saveable.load_state(saved["objects"][saveable.id])

## Second step, after those deferred calls: positions win over what the level did at its start.
func _restore_objects(level: Node) -> void:
	if not is_instance_valid(level) or level.get_instance_id() != _level_id:
		return
	var saved := _get_saved(level)
	var was_visited := _levels.has(level.scene_file_path)
	for saveable in _get_saveables(level):
		if saveable.target.is_queued_for_deletion():
			continue
		if saveable.is_spawned:
			if was_visited:
				saveable.target.queue_free() # spawned again by the level's start; the saved ones follow
		elif saved["objects"].has(saveable.id) and (not saveable.is_carried() or _loading_slot > 0):
			saveable.load_transform(saved["objects"][saveable.id])
	for entry: Dictionary in saved["spawned"]:
		_respawn(level, entry)
	_is_restoring = false
	if _loading_slot > 0:
		var slot := _loading_slot
		_loading_slot = 0
		_loaded_at_frame = Engine.get_physics_frames()
		SignalBus.game_loaded.emit(slot)

func _respawn(level: Node, entry: Dictionary) -> void:
	var path: String = entry["scene"]
	if not path.begins_with("res://") or not ResourceLoader.exists(path, "PackedScene"):
		push_warning("SaveManager: \"%s\" does not exist any more; a saved object is left out." % path)
		return
	var node := (load(path) as PackedScene).instantiate()
	node.name = entry["name"]
	var parent := level.get_node_or_null(entry["parent"])
	if parent == null:
		parent = level
	# Before add_child, so that its _ready already sees the right place.
	if node is Node2D and entry.has("position"):
		var origin := (parent as CanvasItem).get_global_transform() if parent is CanvasItem else Transform2D.IDENTITY
		(node as Node2D).position = origin.affine_inverse() * (entry["position"] as Vector2)
		(node as Node2D).rotation = entry.get("rotation", 0.0)
	parent.add_child(node)
	for saveable in _get_saveables(node):
		if saveable.target == node:
			saveable.load_state(entry)

## Remembers the running level and the player as they are now.
func _capture(level: Node, player_position: Vector2 = Vector2.INF) -> void:
	var objects := {}
	var spawned := []
	var gone := {}
	for id: String in _placed:
		gone[id] = true # until its node is found below
	for saveable in _get_saveables(level):
		if saveable.id == "":
			continue
		var is_gone := saveable.is_gone()
		if is_gone and not saveable.is_carried():
			if not saveable.remember_gone:
				gone.erase(saveable.id)
			continue
		gone.erase(saveable.id)
		var place := saveable.save_transform()
		if saveable.is_carried():
			if not is_gone:
				_players[str(saveable.target.name)] = saveable.save_state()
			if player_position != Vector2.INF and not place.is_empty():
				place["position"] = player_position
			objects[saveable.id] = place
			continue
		var entry := saveable.save_state()
		entry.merge(place)
		if saveable.is_spawned:
			entry["scene"] = saveable.target.scene_file_path
			entry["parent"] = str(level.get_path_to(saveable.target.get_parent()))
			entry["name"] = str(saveable.target.name)
			spawned.append(entry)
		else:
			objects[saveable.id] = entry
	_levels[level.scene_file_path] = {"objects": objects, "gone": gone.keys(), "spawned": spawned}

func _get_saved(level: Node) -> Dictionary:
	return _levels.get(level.scene_file_path, {"objects": {}, "gone": [], "spawned": []})

func _get_saveables(root: Node) -> Array[Saveable]:
	var found: Array[Saveable] = []
	for node in get_tree().get_nodes_in_group(Saveable.GROUP):
		if root.is_ancestor_of(node):
			found.append(node)
	return found

## The scene root: the ancestor directly below the window.
func _get_level(node: Node) -> Node:
	while node.get_parent() != get_tree().root:
		node = node.get_parent()
	return node

## Nodes that come with the level have a chain of owners up to its root. Where that chain ends early,
## the node was added by code. Null = it came with the level.
func _find_spawned_root(node: Node, level: Node) -> Node:
	while node != level:
		if node.owner == null:
			return node
		node = node.owner
	return null

func _forget_run() -> void:
	_levels = {}
	_players = {}
	play_time = 0.0
	_has_run_save = false
	_save_on_arrival = false

func _on_loading_started(_scene_path: String) -> void:
	var level := get_tree().current_scene
	# A level that is being left. After load_game() the memory already holds the loaded run.
	if level != null and level.get_instance_id() == _level_id and _loading_slot == 0 \
			and GameState.is_game_active and not _is_restoring:
		_capture(level)

func _on_loading_finished(_scene_path: String) -> void:
	if _save_on_arrival:
		_save_on_arrival = false
		save_game.call_deferred() # after _restore_objects

# ==============================================================================
# FILES
# ==============================================================================
func _get_path(slot: int) -> String:
	return save_dir.path_join("slot_%d.save" % slot)

## Writes beside the old file first, so a crash or a full disk never costs the last good save.
func _write(slot: int, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var path := _get_path(slot)
	var temp := path + ".tmp"
	var file: FileAccess
	if config.file_format == SaveConfig.FileFormat.ENCRYPTED:
		if config.password == "":
			push_error("SaveManager: set a password in SaveConfig.tres for encrypted saves.")
			return false
		file = FileAccess.open_encrypted_with_pass(temp, FileAccess.WRITE, config.password)
	else:
		file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: cannot write %s (%s)." % [temp, error_string(FileAccess.get_open_error())])
		return false
	var ok: bool
	match config.file_format:
		SaveConfig.FileFormat.JSON:
			ok = file.store_string(JSON.stringify(_to_json(data), "\t"))
		SaveConfig.FileFormat.BINARY:
			ok = file.store_buffer(BINARY_MAGIC.to_ascii_buffer()) and file.store_var(data)
		_:
			ok = file.store_var(data)
	file.close()
	if not ok:
		push_error("SaveManager: writing %s failed." % temp)
		DirAccess.remove_absolute(temp)
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	var error := DirAccess.rename_absolute(temp, path)
	if error != OK:
		push_error("SaveManager: cannot write %s (%s)." % [path, error_string(error)])
	return error == OK

## The slot's content, or that of its backup when the file is missing or damaged. {} = nothing usable.
func _read(slot: int) -> Dictionary:
	var path := _get_path(slot)
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var data: Variant = _read_file(candidate)
		if data is Dictionary and data.get("info") is Dictionary and data.get("version", 0) <= VERSION:
			return data
		push_warning("SaveManager: %s is damaged or from another version of the game." % candidate)
	return {}

func _read_file(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var magic := file.get_buffer(4).get_string_from_ascii()
	if magic == ENCRYPTED_MAGIC:
		file = FileAccess.open_encrypted_with_pass(path, FileAccess.READ, config.password)
		return file.get_var() if file else null
	if config.file_format == SaveConfig.FileFormat.ENCRYPTED:
		return null # edited or made elsewhere
	# get_var() without arguments never creates objects, so a save file cannot bring its own scripts.
	if magic == BINARY_MAGIC:
		return file.get_var()
	var json := JSON.new()
	return _from_json(json.data) if json.parse(FileAccess.get_file_as_string(path)) == OK else null

## Dictionaries with text keys become plain JSON objects, so the file is easy to read. Everything else
## goes through JSON.from_native(), which keeps the exact type ("i:5" = whole number 5).
func _to_json(value: Variant) -> Variant:
	if value is Dictionary and not value.has("type") and value.keys().all(func(key: Variant) -> bool: return key is String):
		var result := {}
		for key: String in value:
			result[key] = _to_json(value[key])
		return result
	if value is Array and not value.is_typed():
		return value.map(_to_json)
	return JSON.from_native(value)

func _from_json(value: Variant) -> Variant:
	if value is Dictionary and not value.has("type"):
		var result := {}
		for key: String in value:
			result[key] = _from_json(value[key])
		return result
	if value is Array:
		return value.map(_from_json)
	return JSON.to_native(value)
