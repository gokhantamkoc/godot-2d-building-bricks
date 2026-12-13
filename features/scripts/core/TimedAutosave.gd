class_name TimedAutosave
extends Node
## Attach it anywhere in a level (e.g. under Main) and the game saves itself every few minutes of play.
## Pauses and menus do not count, and any other save (checkpoint, pause menu) restarts the wait.

@export_range(0.05, 60.0, 0.05, "or_greater", "suffix:min") var interval_minutes: float = 5.0
## Side view: wait until the player stands on the floor, so that nobody is saved falling into a pit.
@export var wait_for_floor: bool = false
@export var player_group: StringName = &"player"

var _elapsed: float = 0.0

func _ready() -> void:
	SignalBus.game_saved.connect(func(_slot: int) -> void: _elapsed = 0.0)

func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < interval_minutes * 60.0 or not _is_safe():
		return
	_elapsed = 0.0
	SaveManager.save_game()

func _is_safe() -> bool:
	var player := get_tree().get_first_node_in_group(player_group) as CharacterBody2D
	return SaveManager.can_save() and (not wait_for_floor or player == null or player.is_on_floor())
