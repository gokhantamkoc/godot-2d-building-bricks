class_name LevelAutosave
extends Node
## Attach it anywhere in a level (e.g. under Main) and the game saves itself when SignalBus.level_completed
## is emitted, and again at the start of the level that follows, so Continue begins there.

func _ready() -> void:
	SignalBus.level_completed.connect(_on_level_completed)

func _on_level_completed(_level_index: int) -> void:
	SaveManager.save_on_arrival()
	# After the other listeners have added the bonus score or built the next level.
	SaveManager.save_game.call_deferred()
